package com.arcadia.platform.modules.leaderboard.infrastructure;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ZSetOperations;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

@Component
public class RedisLeaderboardStore {

    private static final Logger log = LoggerFactory.getLogger(RedisLeaderboardStore.class);
    private static final String KEY_PREFIX = "arcadia:leaderboard:";

    private final StringRedisTemplate redisTemplate;

    public RedisLeaderboardStore(StringRedisTemplate redisTemplate) {
        this.redisTemplate = redisTemplate;
    }

    public void incrementScore(String gameSlug, UUID playerId, long scoreDelta) {
        try {
            redisTemplate.opsForZSet().incrementScore(KEY_PREFIX + gameSlug, playerId.toString(), scoreDelta);
        } catch (RuntimeException ex) {
            log.warn("Redis unavailable while updating leaderboard ZSET for {}: {}", gameSlug, ex.getMessage());
        }
    }

    public void setScore(String gameSlug, UUID playerId, long totalScore) {
        try {
            redisTemplate.opsForZSet().add(KEY_PREFIX + gameSlug, playerId.toString(), totalScore);
        } catch (RuntimeException ex) {
            log.warn("Redis unavailable while seeding leaderboard ZSET for {}: {}", gameSlug, ex.getMessage());
        }
    }

    public Optional<List<RankedPlayerScore>> getTopScores(String gameSlug, int limit) {
        try {
            Set<ZSetOperations.TypedTuple<String>> tuples = redisTemplate.opsForZSet()
                    .reverseRangeWithScores(KEY_PREFIX + gameSlug, 0, Math.max(0, limit - 1));
            if (tuples == null || tuples.isEmpty()) {
                return Optional.empty();
            }
            List<RankedPlayerScore> result = new ArrayList<>(tuples.size());
            for (ZSetOperations.TypedTuple<String> tuple : tuples) {
                if (tuple.getValue() != null && tuple.getScore() != null) {
                    result.add(new RankedPlayerScore(UUID.fromString(tuple.getValue()), Math.round(tuple.getScore())));
                }
            }
            return result.isEmpty() ? Optional.empty() : Optional.of(result);
        } catch (RuntimeException ex) {
            log.warn("Redis unavailable while reading leaderboard ZSET for {}; falling back to DB: {}", gameSlug, ex.getMessage());
            return Optional.empty();
        }
    }

    public record RankedPlayerScore(UUID playerId, long totalScore) {
    }
}
