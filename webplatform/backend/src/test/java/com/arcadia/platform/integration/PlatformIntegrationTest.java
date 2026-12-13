package com.arcadia.platform.integration;

import com.arcadia.platform.modules.catalog.application.GameListResponse;
import com.arcadia.platform.modules.catalog.application.GameResponse;
import com.arcadia.platform.modules.catalog.application.UpdateGameStatusRequest;
import com.arcadia.platform.modules.catalog.application.UpsertGameRequest;
import com.arcadia.platform.modules.catalog.domain.GameStatus;
import com.arcadia.platform.modules.gamelaunch.application.LaunchGameResponse;
import com.arcadia.platform.modules.gamelaunch.application.RedeemTicketRequest;
import com.arcadia.platform.modules.gamelaunch.application.RedeemTicketResponse;
import com.arcadia.platform.modules.player.application.PlayerProfileResponse;
import com.arcadia.platform.modules.player.application.UpdateProfileRequest;
import com.arcadia.platform.shared.security.SecurityConfig;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@Testcontainers
class PlatformIntegrationTest {

    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("platform_db")
            .withUsername("arcadia")
            .withPassword("arcadia_dev");

    private static final String PLAYER_TOKEN = "player-jwt-token";
    private static final String ADMIN_TOKEN = "admin-jwt-token";
    private static final UUID PLAYER_SUB = UUID.fromString("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1");
    private static final UUID ADMIN_SUB = UUID.fromString("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1");

    @Autowired
    private TestRestTemplate restTemplate;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @BeforeEach
    void configureMockJwtDecoder() {
        when(jwtDecoder.decode(PLAYER_TOKEN)).thenReturn(buildJwt(PLAYER_TOKEN, PLAYER_SUB, "player1", "player1@arcadia.local", List.of("PLAYER")));
        when(jwtDecoder.decode(ADMIN_TOKEN)).thenReturn(buildJwt(ADMIN_TOKEN, ADMIN_SUB, "admin1", "admin1@arcadia.local", List.of("PLAYER", "ADMIN")));
    }

    @Test
    void playerAutoProvisionAndProfileUpdateWorkEndToEnd() {
        ResponseEntity<PlayerProfileResponse> meResp = restTemplate.exchange(
                "/api/v1/players/me",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(PLAYER_TOKEN)),
                PlayerProfileResponse.class
        );

        assertThat(meResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(meResp.getBody()).isNotNull();
        assertThat(meResp.getBody().displayName()).isEqualTo("player1");
        assertThat(meResp.getBody().roles()).contains("PLAYER");

        UpdateProfileRequest updateReq = new UpdateProfileRequest(
                "ArcadiaHero",
                "https://example.com/avatar.png",
                "Ready for battle"
        );
        ResponseEntity<PlayerProfileResponse> updatedResp = restTemplate.exchange(
                "/api/v1/players/me",
                HttpMethod.PUT,
                new HttpEntity<>(updateReq, bearerHeaders(PLAYER_TOKEN)),
                PlayerProfileResponse.class
        );
        assertThat(updatedResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(updatedResp.getBody()).isNotNull();
        assertThat(updatedResp.getBody().displayName()).isEqualTo("ArcadiaHero");
        assertThat(updatedResp.getBody().bio()).isEqualTo("Ready for battle");

        // Validation error returns RFC 7807 ProblemDetail
        UpdateProfileRequest invalidReq = new UpdateProfileRequest("x", null, null);
        ResponseEntity<ProblemDetail> invalidResp = restTemplate.exchange(
                "/api/v1/players/me",
                HttpMethod.PUT,
                new HttpEntity<>(invalidReq, bearerHeaders(PLAYER_TOKEN)),
                ProblemDetail.class
        );
        assertThat(invalidResp.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(invalidResp.getBody()).isNotNull();
        assertThat(invalidResp.getBody().getStatus()).isEqualTo(400);
    }

    @Test
    void catalogPublicListingAndAdminAuthorizationWork() {
        ResponseEntity<GameListResponse> listResp = restTemplate.getForEntity(
                "/api/v1/games?limit=1",
                GameListResponse.class
        );
        assertThat(listResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(listResp.getBody()).isNotNull();
        assertThat(listResp.getBody().items()).hasSize(1);
        assertThat(listResp.getBody().hasMore()).isTrue();
        assertThat(listResp.getBody().nextCursor()).isNotBlank();

        // Next page via cursor
        ResponseEntity<GameListResponse> page2Resp = restTemplate.getForEntity(
                "/api/v1/games?limit=1&cursor=" + listResp.getBody().nextCursor(),
                GameListResponse.class
        );
        assertThat(page2Resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(page2Resp.getBody()).isNotNull();
        assertThat(page2Resp.getBody().items()).hasSize(1);
        assertThat(page2Resp.getBody().items().get(0).slug())
                .isNotEqualTo(listResp.getBody().items().get(0).slug());

        // Non-admin cannot create games
        UpsertGameRequest createReq = new UpsertGameRequest(
                "space-runner",
                "Space Runner",
                "Fast arcade runner",
                "Dodge asteroids in retro neon space.",
                "Arcade",
                null,
                "http://localhost:3099",
                "http://localhost:3099"
        );
        ResponseEntity<ProblemDetail> forbiddenResp = restTemplate.exchange(
                "/api/v1/admin/games",
                HttpMethod.POST,
                new HttpEntity<>(createReq, bearerHeaders(PLAYER_TOKEN)),
                ProblemDetail.class
        );
        assertThat(forbiddenResp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);

        // Admin can create and publish game
        ResponseEntity<GameResponse> createdResp = restTemplate.exchange(
                "/api/v1/admin/games",
                HttpMethod.POST,
                new HttpEntity<>(createReq, bearerHeaders(ADMIN_TOKEN)),
                GameResponse.class
        );
        assertThat(createdResp.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(createdResp.getBody()).isNotNull();
        assertThat(createdResp.getBody().status()).isEqualTo(GameStatus.DRAFT);

        ResponseEntity<GameResponse> publishedResp = restTemplate.exchange(
                "/api/v1/admin/games/space-runner/status",
                HttpMethod.PATCH,
                new HttpEntity<>(new UpdateGameStatusRequest(GameStatus.PUBLISHED), bearerHeaders(ADMIN_TOKEN)),
                GameResponse.class
        );
        assertThat(publishedResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(publishedResp.getBody()).isNotNull();
        assertThat(publishedResp.getBody().status()).isEqualTo(GameStatus.PUBLISHED);
    }

    @Test
    void launchTicketRedeemSucceedsAndRejectsReplayExpiredAndWrongGameSlug() {
        // 1. Issue ticket for mock-game
        LaunchGameResponse launch = issueTicket("mock-game", PLAYER_TOKEN);

        // 2. Wrong gameSlug -> 403 Forbidden (using card-war's valid API key)
        ResponseEntity<ProblemDetail> wrongSlugResp = restTemplate.exchange(
                "/internal/v1/launch-tickets/redeem",
                HttpMethod.POST,
                new HttpEntity<>(
                        new RedeemTicketRequest(launch.ticket(), "card-war"),
                        serviceApiKeyHeaders("card-war-dev-api-key")
                ),
                ProblemDetail.class
        );
        assertThat(wrongSlugResp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);

        // 3. Valid redeem -> 200 OK
        ResponseEntity<RedeemTicketResponse> redeemResp = restTemplate.exchange(
                "/internal/v1/launch-tickets/redeem",
                HttpMethod.POST,
                new HttpEntity<>(
                        new RedeemTicketRequest(launch.ticket(), "mock-game"),
                        serviceApiKeyHeaders("mock-game-dev-api-key")
                ),
                RedeemTicketResponse.class
        );
        assertThat(redeemResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(redeemResp.getBody()).isNotNull();
        assertThat(redeemResp.getBody().launchId()).isEqualTo(launch.launchId());
        assertThat(redeemResp.getBody().playerId()).isNotNull();
        assertThat(redeemResp.getBody().roles()).contains("PLAYER");

        // 4. Replay attack -> 409 Conflict
        ResponseEntity<ProblemDetail> replayResp = restTemplate.exchange(
                "/internal/v1/launch-tickets/redeem",
                HttpMethod.POST,
                new HttpEntity<>(
                        new RedeemTicketRequest(launch.ticket(), "mock-game"),
                        serviceApiKeyHeaders("mock-game-dev-api-key")
                ),
                ProblemDetail.class
        );
        assertThat(replayResp.getStatusCode()).isEqualTo(HttpStatus.CONFLICT);

        // 5. Expired ticket -> 410 Gone
        LaunchGameResponse expiredLaunch = issueTicket("mock-game", PLAYER_TOKEN);
        jdbcTemplate.update(
                "UPDATE game_launch_tickets SET expires_at = NOW() - INTERVAL '10 seconds' WHERE id = ?",
                expiredLaunch.launchId()
        );
        ResponseEntity<ProblemDetail> expiredResp = restTemplate.exchange(
                "/internal/v1/launch-tickets/redeem",
                HttpMethod.POST,
                new HttpEntity<>(
                        new RedeemTicketRequest(expiredLaunch.ticket(), "mock-game"),
                        serviceApiKeyHeaders("mock-game-dev-api-key")
                ),
                ProblemDetail.class
        );
        assertThat(expiredResp.getStatusCode()).isEqualTo(HttpStatus.GONE);

        // 6. Missing API key -> 401 Unauthorized
        ResponseEntity<ProblemDetail> missingKeyResp = restTemplate.exchange(
                "/internal/v1/launch-tickets/redeem",
                HttpMethod.POST,
                new HttpEntity<>(new RedeemTicketRequest(launch.ticket(), "mock-game")),
                ProblemDetail.class
        );
        assertThat(missingKeyResp.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    void concurrentRedemptionOfSingleTicketAllowsExactlyOneWinner() throws Exception {
        LaunchGameResponse launch = issueTicket("mock-game", PLAYER_TOKEN);
        int threadCount = 10;

        ExecutorService pool = Executors.newFixedThreadPool(threadCount);
        CountDownLatch readyLatch = new CountDownLatch(threadCount);
        CountDownLatch startLatch = new CountDownLatch(1);
        List<Future<Integer>> futures = new ArrayList<>();

        for (int i = 0; i < threadCount; i++) {
            futures.add(pool.submit(() -> {
                readyLatch.countDown();
                startLatch.await(10, TimeUnit.SECONDS);
                ResponseEntity<String> resp = restTemplate.exchange(
                        "/internal/v1/launch-tickets/redeem",
                        HttpMethod.POST,
                        new HttpEntity<>(
                                new RedeemTicketRequest(launch.ticket(), "mock-game"),
                                serviceApiKeyHeaders("mock-game-dev-api-key")
                        ),
                        String.class
                );
                return resp.getStatusCode().value();
            }));
        }

        assertThat(readyLatch.await(10, TimeUnit.SECONDS)).isTrue();
        startLatch.countDown();

        List<Integer> statusCodes = new ArrayList<>();
        for (Future<Integer> future : futures) {
            statusCodes.add(future.get(15, TimeUnit.SECONDS));
        }
        pool.shutdownNow();

        long okCount = statusCodes.stream().filter(code -> code == 200).count();
        long conflictCount = statusCodes.stream().filter(code -> code == 409).count();

        assertThat(okCount).isEqualTo(1);
        assertThat(conflictCount).isEqualTo(threadCount - 1);
    }

    private LaunchGameResponse issueTicket(String slug, String token) {
        ResponseEntity<LaunchGameResponse> resp = restTemplate.exchange(
                "/api/v1/games/" + slug + "/launch",
                HttpMethod.POST,
                new HttpEntity<>(bearerHeaders(token)),
                LaunchGameResponse.class
        );
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(resp.getBody()).isNotNull();
        return resp.getBody();
    }

    private HttpHeaders bearerHeaders(String token) {
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(token);
        headers.setContentType(MediaType.APPLICATION_JSON);
        return headers;
    }

    private HttpHeaders serviceApiKeyHeaders(String apiKey) {
        HttpHeaders headers = new HttpHeaders();
        headers.set(SecurityConfig.SERVICE_API_KEY_HEADER, apiKey);
        headers.setContentType(MediaType.APPLICATION_JSON);
        return headers;
    }

    private Jwt buildJwt(String tokenValue, UUID sub, String username, String email, List<String> roles) {
        Instant now = Instant.now();
        return Jwt.withTokenValue(tokenValue)
                .header("alg", "RS256")
                .subject(sub.toString())
                .claim("preferred_username", username)
                .claim("email", email)
                .claim("realm_access", Map.of("roles", roles))
                .issuedAt(now)
                .expiresAt(now.plusSeconds(3600))
                .build();
    }
}
