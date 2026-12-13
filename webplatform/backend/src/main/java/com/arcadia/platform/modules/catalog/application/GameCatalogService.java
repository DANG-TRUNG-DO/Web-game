package com.arcadia.platform.modules.catalog.application;

import com.arcadia.platform.modules.catalog.domain.Game;
import com.arcadia.platform.modules.catalog.domain.GameStatus;
import com.arcadia.platform.modules.catalog.infrastructure.GameRepository;
import com.arcadia.platform.shared.kernel.ApiException;
import com.arcadia.platform.shared.kernel.Sha256Hasher;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class GameCatalogService implements GameCatalogLookup {

    private static final int DEFAULT_LIMIT = 20;
    private static final int MAX_LIMIT = 50;

    private final GameRepository gameRepository;

    public GameCatalogService(GameRepository gameRepository) {
        this.gameRepository = gameRepository;
    }

    @Transactional(readOnly = true)
    public GameListResponse listPublishedGames(String genre, String q, String cursor, Integer limit) {
        int pageSize = normalizeLimit(limit);
        String normalizedGenre = (genre == null || genre.isBlank()) ? null : genre.trim().toLowerCase();
        String searchPattern = (q == null || q.isBlank()) ? null : "%" + q.trim().toLowerCase() + "%";
        PageRequest pageRequest = PageRequest.of(0, pageSize + 1);

        List<Game> rows;
        if (cursor == null || cursor.isBlank()) {
            rows = gameRepository.findPublishedFirstPage(
                    GameStatus.PUBLISHED, normalizedGenre, searchPattern, pageRequest
            );
        } else {
            DecodedCursor decoded = decodeCursor(cursor);
            rows = gameRepository.findPublishedAfterCursor(
                    GameStatus.PUBLISHED, normalizedGenre, searchPattern,
                    decoded.createdAt(), decoded.id(), pageRequest
            );
        }

        boolean hasMore = rows.size() > pageSize;
        List<Game> pageItems = hasMore ? rows.subList(0, pageSize) : rows;
        String nextCursor = hasMore
                ? encodeCursor(pageItems.get(pageItems.size() - 1))
                : null;

        List<GameResponse> responses = pageItems.stream().map(this::toResponse).toList();
        return new GameListResponse(responses, nextCursor, hasMore);
    }

    @Transactional(readOnly = true)
    public GameResponse getGameBySlug(String slug) {
        Game game = gameRepository.findBySlug(slug)
                .orElseThrow(() -> ApiException.notFound("Game not found: " + slug));
        return toResponse(game);
    }

    @Transactional(readOnly = true)
    public List<GameResponse> listAllGamesForAdmin() {
        return gameRepository.findAllByOrderByCreatedAtDescIdDesc()
                .stream()
                .map(this::toResponse)
                .toList();
    }

    @Transactional
    public GameResponse createGame(UpsertGameRequest request) {
        String slug = request.slug().trim();
        if (gameRepository.existsBySlug(slug)) {
            throw ApiException.conflict("A game with slug '" + slug + "' already exists");
        }
        String defaultApiKeyHash = Sha256Hasher.sha256Hex(slug + "-dev-api-key");
        Game game = new Game(
                UUID.randomUUID(),
                slug,
                request.title().trim(),
                request.summary().trim(),
                request.description().trim(),
                request.genre().trim(),
                normalizeOptional(request.coverUrl()),
                request.gameUrl().trim(),
                request.allowedOrigin().trim(),
                GameStatus.DRAFT,
                defaultApiKeyHash,
                Instant.now()
        );
        return toResponse(gameRepository.save(game));
    }

    @Transactional
    public GameResponse updateGame(String slug, UpsertGameRequest request) {
        Game game = gameRepository.findBySlug(slug)
                .orElseThrow(() -> ApiException.notFound("Game not found: " + slug));
        game.updateMetadata(
                request.title().trim(),
                request.summary().trim(),
                request.description().trim(),
                request.genre().trim(),
                normalizeOptional(request.coverUrl()),
                request.gameUrl().trim(),
                request.allowedOrigin().trim(),
                Instant.now()
        );
        return toResponse(gameRepository.save(game));
    }

    @Transactional
    public GameResponse updateGameStatus(String slug, GameStatus status) {
        Game game = gameRepository.findBySlug(slug)
                .orElseThrow(() -> ApiException.notFound("Game not found: " + slug));
        game.updateStatus(status, Instant.now());
        return toResponse(gameRepository.save(game));
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<LaunchableGameDto> findBySlug(String slug) {
        return gameRepository.findBySlug(slug)
                .map(g -> new LaunchableGameDto(
                        g.getId(),
                        g.getSlug(),
                        g.getGameUrl(),
                        g.getAllowedOrigin(),
                        g.getStatus() == GameStatus.PUBLISHED,
                        g.getServiceApiKeyHash()
                ));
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

    private String normalizeOptional(String value) {
        return (value == null || value.isBlank()) ? null : value.trim();
    }

    private String encodeCursor(Game game) {
        String raw = game.getCreatedAt().toEpochMilli() + ":" + game.getId();
        return Base64.getUrlEncoder().withoutPadding()
                .encodeToString(raw.getBytes(StandardCharsets.UTF_8));
    }

    private DecodedCursor decodeCursor(String cursor) {
        try {
            String decoded = new String(Base64.getUrlDecoder().decode(cursor), StandardCharsets.UTF_8);
            String[] parts = decoded.split(":", 2);
            if (parts.length != 2) {
                throw new IllegalArgumentException("Invalid cursor format");
            }
            Instant createdAt = Instant.ofEpochMilli(Long.parseLong(parts[0]));
            UUID id = UUID.fromString(parts[1]);
            return new DecodedCursor(createdAt, id);
        } catch (IllegalArgumentException e) {
            throw ApiException.badRequest("Invalid pagination cursor");
        }
    }

    private GameResponse toResponse(Game game) {
        return new GameResponse(
                game.getId(),
                game.getSlug(),
                game.getTitle(),
                game.getSummary(),
                game.getDescription(),
                game.getGenre(),
                game.getCoverUrl(),
                game.getGameUrl(),
                game.getAllowedOrigin(),
                game.getStatus()
        );
    }

    private record DecodedCursor(Instant createdAt, UUID id) {
    }
}
