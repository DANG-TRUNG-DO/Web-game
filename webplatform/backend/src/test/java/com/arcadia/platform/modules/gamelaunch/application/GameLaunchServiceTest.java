package com.arcadia.platform.modules.gamelaunch.application;

import com.arcadia.platform.modules.catalog.application.GameCatalogLookup;
import com.arcadia.platform.modules.catalog.application.LaunchableGameDto;
import com.arcadia.platform.modules.gamelaunch.domain.GameLaunchTicket;
import com.arcadia.platform.modules.gamelaunch.infrastructure.GameLaunchTicketRepository;
import com.arcadia.platform.modules.gamelaunch.infrastructure.LaunchRateLimiter;
import com.arcadia.platform.modules.identity.application.IdentityService;
import com.arcadia.platform.modules.player.application.PlayerLookupService;
import com.arcadia.platform.modules.player.application.PlayerSummaryDto;
import com.arcadia.platform.shared.kernel.ApiException;
import com.arcadia.platform.shared.kernel.Sha256Hasher;
import com.arcadia.platform.shared.security.CurrentUser;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpStatus;

import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class GameLaunchServiceTest {

    @Mock
    private GameLaunchTicketRepository ticketRepository;
    @Mock
    private GameCatalogLookup gameCatalogLookup;
    @Mock
    private PlayerLookupService playerLookupService;
    @Mock
    private IdentityService identityService;
    @Mock
    private LaunchRateLimiter launchRateLimiter;

    private static final Instant FIXED_NOW = Instant.parse("2026-12-13T10:00:00Z");
    private GameLaunchService service;

    @BeforeEach
    void setUp() {
        Clock fixedClock = Clock.fixed(FIXED_NOW, ZoneOffset.UTC);
        service = new GameLaunchService(
                ticketRepository,
                gameCatalogLookup,
                playerLookupService,
                identityService,
                launchRateLimiter,
                60L,
                fixedClock
        );
    }

    @Test
    void issueLaunchTicketStoresSha256HashAndReturnsRawTicket() {
        UUID gameId = UUID.randomUUID();
        UUID playerId = UUID.randomUUID();
        CurrentUser user = new CurrentUser(UUID.randomUUID(), "p1@arcadia.local", "player1", List.of("PLAYER"));
        LaunchableGameDto game = new LaunchableGameDto(
                gameId, "mock-game", "http://localhost:3099", "http://localhost:3099", true,
                Sha256Hasher.sha256Hex("mock-game-dev-api-key")
        );

        when(gameCatalogLookup.findBySlug("mock-game")).thenReturn(Optional.of(game));
        when(playerLookupService.ensurePlayerProvisioned(user))
                .thenReturn(new PlayerSummaryDto(playerId, "player1", null));
        when(ticketRepository.save(any(GameLaunchTicket.class))).thenAnswer(inv -> inv.getArgument(0));

        LaunchGameResponse response = service.issueLaunchTicket("mock-game", user);

        ArgumentCaptor<GameLaunchTicket> captor = ArgumentCaptor.forClass(GameLaunchTicket.class);
        verify(ticketRepository).save(captor.capture());
        GameLaunchTicket saved = captor.getValue();

        assertThat(response.ticket()).hasSizeGreaterThanOrEqualTo(32);
        assertThat(saved.getTicketHash()).isEqualTo(Sha256Hasher.sha256Hex(response.ticket()));
        assertThat(saved.getTicketHash()).isNotEqualTo(response.ticket());
        assertThat(response.gameUrl()).isEqualTo("http://localhost:3099");
        assertThat(response.gameOrigin()).isEqualTo("http://localhost:3099");
        assertThat(response.expiresAt()).isEqualTo(FIXED_NOW.plusSeconds(60));
    }

    @Test
    void issueLaunchTicketRejectsUnpublishedGameWithConflict() {
        CurrentUser user = new CurrentUser(UUID.randomUUID(), "p1@arcadia.local", "player1", List.of("PLAYER"));
        LaunchableGameDto draftGame = new LaunchableGameDto(
                UUID.randomUUID(), "draft-game", "http://localhost:4000", "http://localhost:4000", false, "hash"
        );
        when(gameCatalogLookup.findBySlug("draft-game")).thenReturn(Optional.of(draftGame));

        assertThatThrownBy(() -> service.issueLaunchTicket("draft-game", user))
                .isInstanceOf(ApiException.class)
                .extracting(e -> ((ApiException) e).getStatus())
                .isEqualTo(HttpStatus.CONFLICT);
    }

    @Test
    void redeemTicketRejectsInvalidServiceApiKeyWithUnauthorized() {
        LaunchableGameDto game = new LaunchableGameDto(
                UUID.randomUUID(), "mock-game", "http://localhost:3099", "http://localhost:3099", true,
                Sha256Hasher.sha256Hex("mock-game-dev-api-key")
        );
        when(gameCatalogLookup.findBySlug("mock-game")).thenReturn(Optional.of(game));

        RedeemTicketRequest req = new RedeemTicketRequest("some-valid-length-ticket-token-1234", "mock-game");

        assertThatThrownBy(() -> service.redeemTicket("wrong-api-key", req))
                .isInstanceOf(ApiException.class)
                .extracting(e -> ((ApiException) e).getStatus())
                .isEqualTo(HttpStatus.UNAUTHORIZED);
    }
}
