package com.arcadia.platform.modules.gamelaunch.application;

import com.arcadia.platform.modules.catalog.application.GameCatalogLookup;
import com.arcadia.platform.modules.catalog.application.LaunchableGameDto;
import com.arcadia.platform.modules.gamelaunch.domain.GameLaunchTicket;
import com.arcadia.platform.modules.gamelaunch.domain.LaunchTicketStatus;
import com.arcadia.platform.modules.gamelaunch.infrastructure.GameLaunchTicketRepository;
import com.arcadia.platform.modules.gamelaunch.infrastructure.LaunchRateLimiter;
import com.arcadia.platform.modules.identity.application.IdentityService;
import com.arcadia.platform.modules.identity.application.PlatformUserDto;
import com.arcadia.platform.modules.player.application.PlayerLookupService;
import com.arcadia.platform.modules.player.application.PlayerSummaryDto;
import com.arcadia.platform.shared.kernel.ApiException;
import com.arcadia.platform.shared.kernel.Sha256Hasher;
import com.arcadia.platform.shared.security.CurrentUser;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.security.SecureRandom;
import java.time.Clock;
import java.time.Instant;
import java.util.Base64;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class GameLaunchService {

    private static final int TICKET_RANDOM_BYTES = 32;

    private final GameLaunchTicketRepository ticketRepository;
    private final GameCatalogLookup gameCatalogLookup;
    private final PlayerLookupService playerLookupService;
    private final IdentityService identityService;
    private final LaunchRateLimiter launchRateLimiter;
    private final MeterRegistry meterRegistry;
    private final long ticketTtlSeconds;
    private final Clock clock;
    private final SecureRandom secureRandom = new SecureRandom();

    @Autowired
    public GameLaunchService(
            GameLaunchTicketRepository ticketRepository,
            GameCatalogLookup gameCatalogLookup,
            PlayerLookupService playerLookupService,
            IdentityService identityService,
            LaunchRateLimiter launchRateLimiter,
            MeterRegistry meterRegistry,
            @Value("${arcadia.launch.ticket-ttl-seconds:60}") long ticketTtlSeconds
    ) {
        this(
                ticketRepository,
                gameCatalogLookup,
                playerLookupService,
                identityService,
                launchRateLimiter,
                meterRegistry,
                ticketTtlSeconds,
                Clock.systemUTC()
        );
    }

    GameLaunchService(
            GameLaunchTicketRepository ticketRepository,
            GameCatalogLookup gameCatalogLookup,
            PlayerLookupService playerLookupService,
            IdentityService identityService,
            LaunchRateLimiter launchRateLimiter,
            long ticketTtlSeconds,
            Clock clock
    ) {
        this(
                ticketRepository,
                gameCatalogLookup,
                playerLookupService,
                identityService,
                launchRateLimiter,
                new SimpleMeterRegistry(),
                ticketTtlSeconds,
                clock
        );
    }

    GameLaunchService(
            GameLaunchTicketRepository ticketRepository,
            GameCatalogLookup gameCatalogLookup,
            PlayerLookupService playerLookupService,
            IdentityService identityService,
            LaunchRateLimiter launchRateLimiter,
            MeterRegistry meterRegistry,
            long ticketTtlSeconds,
            Clock clock
    ) {
        this.ticketRepository = ticketRepository;
        this.gameCatalogLookup = gameCatalogLookup;
        this.playerLookupService = playerLookupService;
        this.identityService = identityService;
        this.launchRateLimiter = launchRateLimiter;
        this.meterRegistry = meterRegistry;
        this.ticketTtlSeconds = ticketTtlSeconds;
        this.clock = clock;
    }

    @Transactional
    public LaunchGameResponse issueLaunchTicket(String gameSlug, CurrentUser currentUser) {
        Instant now = clock.instant();
        launchRateLimiter.enforceLimit(currentUser.keycloakSub(), now);

        LaunchableGameDto game = gameCatalogLookup.findBySlug(gameSlug)
                .orElseThrow(() -> ApiException.notFound("Game not found: " + gameSlug));

        if (!game.published()) {
            throw ApiException.conflict("Game is not currently published: " + gameSlug);
        }

        PlayerSummaryDto player = playerLookupService.ensurePlayerProvisioned(currentUser);

        String rawTicket = generateOpaqueTicket();
        String ticketHash = Sha256Hasher.sha256Hex(rawTicket);
        Instant expiresAt = now.plusSeconds(ticketTtlSeconds);

        GameLaunchTicket entity = new GameLaunchTicket(
                UUID.randomUUID(),
                ticketHash,
                game.slug(),
                player.playerId(),
                now,
                expiresAt
        );
        ticketRepository.save(entity);
        meterRegistry.counter("arcadia.launch.tickets.issued", "game", game.slug()).increment();

        return new LaunchGameResponse(
                entity.getId(),
                rawTicket,
                game.gameUrl(),
                game.allowedOrigin(),
                expiresAt
        );
    }

    @Transactional
    public RedeemTicketResponse redeemTicket(String serviceApiKey, RedeemTicketRequest request) {
        String requestedSlug = request.gameSlug().trim();
        LaunchableGameDto game = gameCatalogLookup.findBySlug(requestedSlug)
                .orElseThrow(() -> {
                    meterRegistry.counter("arcadia.launch.tickets.redeemed", "game", requestedSlug, "result", "failure").increment();
                    return ApiException.unauthorized("Invalid service credentials");
                });

        String presentedKeyHash = Sha256Hasher.sha256Hex(serviceApiKey);
        if (!Sha256Hasher.constantTimeEquals(presentedKeyHash, game.serviceApiKeyHash())) {
            meterRegistry.counter("arcadia.launch.tickets.redeemed", "game", game.slug(), "result", "failure").increment();
            throw ApiException.unauthorized("Invalid X-Service-Api-Key");
        }

        String ticketHash = Sha256Hasher.sha256Hex(request.ticket());
        Instant now = clock.instant();

        Optional<GameLaunchTicket> consumed = ticketRepository.consumeValidTicketAtomic(
                ticketHash,
                game.slug(),
                now
        );

        if (consumed.isEmpty()) {
            meterRegistry.counter("arcadia.launch.tickets.redeemed", "game", game.slug(), "result", "failure").increment();
            throw diagnoseRedemptionFailure(ticketHash, game.slug(), now);
        }

        GameLaunchTicket ticket = consumed.get();
        PlayerSummaryDto playerSummary = playerLookupService.findPlayerSummary(ticket.getPlayerId())
                .orElseThrow(() -> ApiException.notFound("Player profile not found for ticket"));
        List<String> roles = identityService.findById(ticket.getPlayerId())
                .map(PlatformUserDto::roles)
                .orElse(List.of("PLAYER"));

        meterRegistry.counter("arcadia.launch.tickets.redeemed", "game", game.slug(), "result", "success").increment();

        return new RedeemTicketResponse(
                ticket.getId(),
                ticket.getPlayerId(),
                playerSummary.displayName(),
                playerSummary.avatarUrl(),
                roles,
                ticket.getIssuedAt()
        );
    }

    private ApiException diagnoseRedemptionFailure(String ticketHash, String expectedGameSlug, Instant now) {
        Optional<GameLaunchTicket> existingOpt = ticketRepository.findByTicketHash(ticketHash);
        if (existingOpt.isEmpty()) {
            return ApiException.unauthorized("Unknown or invalid launch ticket");
        }

        GameLaunchTicket existing = existingOpt.get();
        if (!existing.getGameSlug().equals(expectedGameSlug)) {
            return ApiException.forbidden("Launch ticket does not belong to game: " + expectedGameSlug);
        }
        if (existing.getStatus() == LaunchTicketStatus.CONSUMED) {
            return ApiException.conflict("Launch ticket has already been consumed");
        }
        if (existing.getStatus() == LaunchTicketStatus.EXPIRED || !existing.getExpiresAt().isAfter(now)) {
            return ApiException.gone("Launch ticket has expired");
        }
        return ApiException.conflict("Launch ticket could not be redeemed");
    }

    private String generateOpaqueTicket() {
        byte[] bytes = new byte[TICKET_RANDOM_BYTES];
        secureRandom.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }
}
