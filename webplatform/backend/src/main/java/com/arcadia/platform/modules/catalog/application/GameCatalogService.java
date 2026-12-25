package com.arcadia.platform.modules.catalog.application;

import com.arcadia.platform.modules.catalog.domain.Game;
import com.arcadia.platform.modules.catalog.domain.GameStatus;
import com.arcadia.platform.modules.catalog.infrastructure.CatalogCacheStore;
import com.arcadia.platform.modules.catalog.infrastructure.GameRepository;
import com.arcadia.platform.shared.kernel.ApiException;
import com.arcadia.platform.shared.kernel.Sha256Hasher;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class GameCatalogService implements GameCatalogLookup {

    private static final int DEFAULT_LIMIT = 20;
    private static final int MAX_LIMIT = 50;
    private static final SecureRandom SECURE_RANDOM = new SecureRandom();

    private final GameRepository gameRepository;
    private final CatalogCacheStore catalogCacheStore;

    public GameCatalogService(GameRepository gameRepository, CatalogCacheStore catalogCacheStore) {
        this.gameRepository = gameRepository;
        this.catalogCacheStore = catalogCacheStore;
    }

    @Transactional(readOnly = true)
    public GameListResponse listPublishedGames(String genre, String q, String cursor, Integer limit) {
        int pageSize = normalizeLimit(limit);
        String normalizedGenre = (genre == null || genre.isBlank()) ? null : genre.trim().toLowerCase();
        String normalizedQuery = (q == null || q.isBlank()) ? null : q.trim().toLowerCase();
        String normalizedCursor = (cursor == null || cursor.isBlank()) ? null : cursor.trim();

        Optional<GameListResponse> cached = catalogCacheStore.getList(
                normalizedGenre, normalizedQuery, normalizedCursor, pageSize
        );
        if (cached.isPresent()) {
            return cached.get();
        }

        String searchPattern = normalizedQuery == null ? null : "%" + normalizedQuery + "%";
        PageRequest pageRequest = PageRequest.of(0, pageSize + 1);

        List<Game> rows;
        if (normalizedCursor == null) {
            rows = gameRepository.findPublishedFirstPage(
                    GameStatus.PUBLISHED, normalizedGenre, searchPattern, pageRequest
            );
        } else {
            DecodedCursor decoded = decodeCursor(normalizedCursor);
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
        GameListResponse response = new GameListResponse(responses, nextCursor, hasMore);
        catalogCacheStore.putList(normalizedGenre, normalizedQuery, normalizedCursor, pageSize, response);
        return response;
    }

    @Transactional(readOnly = true)
    public GameResponse getGameBySlug(String slug) {
        Optional<GameResponse> cached = catalogCacheStore.getBySlug(slug);
        if (cached.isPresent()) {
            return cached.get();
        }
        Game game = gameRepository.findBySlug(slug)
                .orElseThrow(() -> ApiException.notFound("Game not found: " + slug));
        GameResponse response = toResponse(game);
        catalogCacheStore.putBySlug(slug, response);
        return response;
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
        String plaintextApiKey = generateSecureApiKey();
        String apiKeyHash = Sha256Hasher.sha256Hex(plaintextApiKey);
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
                apiKeyHash,
                Instant.now()
        );
        Game savedEntity = gameRepository.save(game);
        catalogCacheStore.evictForSlugAndInvalidateLists(slug);
        return toResponse(savedEntity, plaintextApiKey);
    }

    @Transactional
    public RotateApiKeyResponse rotateApiKey(String slug) {
        Game game = gameRepository.findBySlug(slug)
                .orElseThrow(() -> ApiException.notFound("Game not found: " + slug));
        String plaintextApiKey = generateSecureApiKey();
        Instant now = Instant.now();
        game.rotateServiceApiKey(Sha256Hasher.sha256Hex(plaintextApiKey), now);
        gameRepository.save(game);
        catalogCacheStore.evictForSlugAndInvalidateLists(slug);
        return new RotateApiKeyResponse(game.getSlug(), plaintextApiKey, now);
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
        GameResponse saved = toResponse(gameRepository.save(game));
        catalogCacheStore.evictForSlugAndInvalidateLists(slug);
        return saved;
    }

    @Transactional
    public GameResponse updateGameStatus(String slug, GameStatus status) {
        Game game = gameRepository.findBySlug(slug)
                .orElseThrow(() -> ApiException.notFound("Game not found: " + slug));
        game.updateStatus(status, Instant.now());
        GameResponse saved = toResponse(gameRepository.save(game));
        catalogCacheStore.evictForSlugAndInvalidateLists(slug);
        return saved;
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

    private String generateSecureApiKey() {
        byte[] bytes = new byte[32];
        SECURE_RANDOM.nextBytes(bytes);
        return "arc_" + Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private GameResponse toResponse(Game game) {
        return toResponse(game, null);
    }

    private GameResponse toResponse(Game game, String oneTimeApiKey) {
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
                game.getStatus(),
                oneTimeApiKey
        );
    }

    private record DecodedCursor(Instant createdAt, UUID id) {
    }
}
