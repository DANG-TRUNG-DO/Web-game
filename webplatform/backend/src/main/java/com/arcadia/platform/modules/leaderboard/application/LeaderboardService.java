package com.arcadia.platform.modules.leaderboard.application;

import com.arcadia.platform.modules.catalog.application.GameCatalogLookup;
import com.arcadia.platform.modules.leaderboard.domain.LeaderboardScore;
import com.arcadia.platform.modules.leaderboard.infrastructure.LeaderboardScoreRepository;
import com.arcadia.platform.modules.leaderboard.infrastructure.RedisLeaderboardStore;
import com.arcadia.platform.modules.player.application.PlayerLookupService;
import com.arcadia.platform.modules.player.application.PlayerSummaryDto;
import com.arcadia.platform.shared.kernel.ApiException;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
public class LeaderboardService implements LeaderboardUpdater {

    private static final int DEFAULT_LIMIT = 20;
    private static final int MAX_LIMIT = 100;

    private final LeaderboardScoreRepository scoreRepository;
    private final RedisLeaderboardStore redisLeaderboardStore;
    private final PlayerLookupService playerLookupService;
    private final GameCatalogLookup gameCatalogLookup;

    public LeaderboardService(
            LeaderboardScoreRepository scoreRepository,
            RedisLeaderboardStore redisLeaderboardStore,
            PlayerLookupService playerLookupService,
            GameCatalogLookup gameCatalogLookup
    ) {
        this.scoreRepository = scoreRepository;
        this.redisLeaderboardStore = redisLeaderboardStore;
        this.playerLookupService = playerLookupService;
        this.gameCatalogLookup = gameCatalogLookup;
    }

    @Override
    @Transactional
    public void recordMatchScore(String gameSlug, UUID playerId, int scoreDelta, boolean won, Instant occurredAt) {
        int safeScore = Math.max(0, scoreDelta);
        int winDelta = won ? 1 : 0;
        scoreRepository.upsertScoreAtomic(gameSlug, playerId, safeScore, winDelta, occurredAt);

        Runnable syncRedis = () -> {
            if (redisLeaderboardStore.hasLeaderboard(gameSlug)) {
                redisLeaderboardStore.incrementScore(gameSlug, playerId, safeScore);
            } else {
                // Rehydrate full leaderboard from PostgreSQL so a write on an empty Redis
                // never creates a 1-player partial ZSET.
                rehydrateFullLeaderboard(gameSlug);
            }
        };

        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    syncRedis.run();
                }
            });
        } else {
            syncRedis.run();
        }
    }

    @Transactional(readOnly = true)
    public LeaderboardResponse getLeaderboard(String gameSlug, Integer limit) {
        String normalizedSlug = gameSlug.trim();
        if (gameCatalogLookup.findBySlug(normalizedSlug).isEmpty()) {
            throw ApiException.notFound("Game not found: " + normalizedSlug);
        }

        int topN = normalizeLimit(limit);
        Optional<List<RedisLeaderboardStore.RankedPlayerScore>> redisTop =
                redisLeaderboardStore.getTopScores(normalizedSlug, topN);

        if (redisTop.isPresent()) {
            List<RedisLeaderboardStore.RankedPlayerScore> ranked = redisTop.get();
            List<UUID> ids = ranked.stream().map(RedisLeaderboardStore.RankedPlayerScore::playerId).toList();
            Map<UUID, LeaderboardScore> statsByPlayer = scoreRepository
                    .findByIdGameSlugAndIdPlayerIdIn(normalizedSlug, ids)
                    .stream()
                    .collect(Collectors.toMap(LeaderboardScore::getPlayerId, Function.identity()));

            List<LeaderboardEntryResponse> entries = new ArrayList<>(ranked.size());
            int rank = 1;
            for (RedisLeaderboardStore.RankedPlayerScore item : ranked) {
                PlayerSummaryDto player = playerLookupService.findPlayerSummary(item.playerId())
                        .orElse(new PlayerSummaryDto(item.playerId(), "Player-" + item.playerId().toString().substring(0, 8), null));
                LeaderboardScore stats = statsByPlayer.get(item.playerId());
                entries.add(new LeaderboardEntryResponse(
                        rank++,
                        item.playerId(),
                        player.displayName(),
                        player.avatarUrl(),
                        item.totalScore(),
                        stats != null ? stats.getMatchesPlayed() : 0,
                        stats != null ? stats.getWins() : 0
                ));
            }
            return new LeaderboardResponse(normalizedSlug, entries);
        }

        // Fallback & full cache rehydration from PostgreSQL so Redis contains all players
        List<LeaderboardScore> allDbRows = rehydrateFullLeaderboard(normalizedSlug);
        List<LeaderboardScore> pageRows = allDbRows.subList(0, Math.min(topN, allDbRows.size()));
        List<LeaderboardEntryResponse> entries = new ArrayList<>(pageRows.size());
        int rank = 1;
        for (LeaderboardScore row : pageRows) {
            PlayerSummaryDto player = playerLookupService.findPlayerSummary(row.getPlayerId())
                    .orElse(new PlayerSummaryDto(row.getPlayerId(), "Player-" + row.getPlayerId().toString().substring(0, 8), null));
            entries.add(new LeaderboardEntryResponse(
                    rank++,
                    row.getPlayerId(),
                    player.displayName(),
                    player.avatarUrl(),
                    row.getTotalScore(),
                    row.getMatchesPlayed(),
                    row.getWins()
            ));
        }
        return new LeaderboardResponse(normalizedSlug, entries);
    }

    private List<LeaderboardScore> rehydrateFullLeaderboard(String gameSlug) {
        List<LeaderboardScore> allRows = scoreRepository.findByIdGameSlugOrderByTotalScoreDescUpdatedAtAsc(gameSlug);
        if (!allRows.isEmpty()) {
            Map<UUID, Long> scoreMap = allRows.stream()
                    .collect(Collectors.toMap(LeaderboardScore::getPlayerId, LeaderboardScore::getTotalScore, (a, b) -> a));
            redisLeaderboardStore.setScores(gameSlug, scoreMap);
        }
        return allRows;
    }

    private int normalizeLimit(Integer limit) {
        if (limit == null) {
            return DEFAULT_LIMIT;
        }
        if (limit < 1 || limit > MAX_LIMIT) {
            throw ApiException.badRequest("limit must be between 1 and " + MAX_LIMIT);
        }
        return limit;
    }
}
