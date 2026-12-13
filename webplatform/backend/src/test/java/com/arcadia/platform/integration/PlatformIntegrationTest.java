package com.arcadia.platform.integration;

import com.arcadia.platform.modules.activity.application.GameMatchCompletedEvent;
import com.arcadia.platform.modules.activity.application.PlayerActivityListResponse;
import com.arcadia.platform.modules.catalog.application.GameListResponse;
import com.arcadia.platform.modules.catalog.application.GameResponse;
import com.arcadia.platform.modules.catalog.application.UpdateGameStatusRequest;
import com.arcadia.platform.modules.catalog.application.UpsertGameRequest;
import com.arcadia.platform.modules.catalog.domain.GameStatus;
import com.arcadia.platform.modules.gamelaunch.application.LaunchGameResponse;
import com.arcadia.platform.modules.gamelaunch.application.RedeemTicketRequest;
import com.arcadia.platform.modules.gamelaunch.application.RedeemTicketResponse;
import com.arcadia.platform.modules.leaderboard.application.LeaderboardResponse;
import com.arcadia.platform.modules.player.application.PlayerProfileResponse;
import com.arcadia.platform.modules.player.application.UpdateProfileRequest;
import com.arcadia.platform.shared.security.SecurityConfig;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.apache.kafka.clients.consumer.Consumer;
import org.apache.kafka.clients.consumer.ConsumerConfig;
import org.apache.kafka.clients.consumer.ConsumerRecords;
import org.apache.kafka.common.serialization.StringDeserializer;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.actuate.observability.AutoConfigureObservability;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ProblemDetail;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.kafka.core.DefaultKafkaConsumerFactory;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.test.EmbeddedKafkaBroker;
import org.springframework.kafka.test.context.EmbeddedKafka;
import org.springframework.kafka.test.utils.KafkaTestUtils;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.utility.DockerImageName;

import java.time.Duration;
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

@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.kafka.bootstrap-servers=${spring.embedded.kafka.brokers}",
                "arcadia.launch.rate-limit-per-minute=10"
        }
)
@AutoConfigureObservability(tracing = false)
@EmbeddedKafka(
        partitions = 1,
        topics = {"arcadia.game.events.v1", "arcadia.game.events.v1.dlq"}
)
@Testcontainers
class PlatformIntegrationTest {

    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine")
            .withDatabaseName("platform_db")
            .withUsername("arcadia")
            .withPassword("arcadia_dev");

    @Container
    @SuppressWarnings("resource")
    static GenericContainer<?> redis = new GenericContainer<>(DockerImageName.parse("redis:7-alpine"))
            .withExposedPorts(6379);

    @DynamicPropertySource
    static void registerRedisProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.data.redis.host", redis::getHost);
        registry.add("spring.data.redis.port", () -> redis.getMappedPort(6379));
    }

    private static final String PLAYER_TOKEN = "player-jwt-token";
    private static final String RATE_LIMIT_TOKEN = "ratelimit-jwt-token";
    private static final String ADMIN_TOKEN = "admin-jwt-token";
    private static final UUID PLAYER_SUB = UUID.fromString("aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1");
    private static final UUID RATE_LIMIT_SUB = UUID.fromString("cccccccc-cccc-4ccc-8ccc-ccccccccccc1");
    private static final UUID ADMIN_SUB = UUID.fromString("bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1");

    @Autowired
    private TestRestTemplate restTemplate;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @Autowired
    private StringRedisTemplate redisTemplate;

    @Autowired
    private KafkaTemplate<String, String> kafkaTemplate;

    @Autowired
    private EmbeddedKafkaBroker embeddedKafkaBroker;

    @Autowired
    private ObjectMapper objectMapper;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @BeforeEach
    void configureMockJwtDecoder() {
        when(jwtDecoder.decode(PLAYER_TOKEN))
                .thenReturn(buildJwt(PLAYER_TOKEN, PLAYER_SUB, "player1", "player1@arcadia.local", List.of("PLAYER")));
        when(jwtDecoder.decode(RATE_LIMIT_TOKEN))
                .thenReturn(buildJwt(RATE_LIMIT_TOKEN, RATE_LIMIT_SUB, "spammer1", "spammer1@arcadia.local", List.of("PLAYER")));
        when(jwtDecoder.decode(ADMIN_TOKEN))
                .thenReturn(buildJwt(ADMIN_TOKEN, ADMIN_SUB, "admin1", "admin1@arcadia.local", List.of("PLAYER", "ADMIN")));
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
    void catalogPublicListingRedisCacheEvictionAndAdminAuthorizationWork() {
        ResponseEntity<GameListResponse> listResp = restTemplate.getForEntity(
                "/api/v1/games?limit=1",
                GameListResponse.class
        );
        assertThat(listResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(listResp.getBody()).isNotNull();
        assertThat(listResp.getBody().items()).hasSize(1);
        assertThat(listResp.getBody().hasMore()).isTrue();
        assertThat(listResp.getBody().nextCursor()).isNotBlank();

        ResponseEntity<GameListResponse> page2Resp = restTemplate.getForEntity(
                "/api/v1/games?limit=1&cursor=" + listResp.getBody().nextCursor(),
                GameListResponse.class
        );
        assertThat(page2Resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(page2Resp.getBody()).isNotNull();
        assertThat(page2Resp.getBody().items()).hasSize(1);
        assertThat(page2Resp.getBody().items().get(0).slug())
                .isNotEqualTo(listResp.getBody().items().get(0).slug());

        // Cache-Aside check: first GET populates Redis, second GET hits Redis
        redisTemplate.delete("arcadia:catalog:slug:mock-game");
        ResponseEntity<GameResponse> slugMiss = restTemplate.getForEntity("/api/v1/games/mock-game", GameResponse.class);
        assertThat(slugMiss.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(redisTemplate.hasKey("arcadia:catalog:slug:mock-game")).isTrue();

        ResponseEntity<GameResponse> slugHit = restTemplate.getForEntity("/api/v1/games/mock-game", GameResponse.class);
        assertThat(slugHit.getStatusCode()).isEqualTo(HttpStatus.OK);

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

        // Admin creates, publishes, and updates game -> evicts Redis cache
        ResponseEntity<GameResponse> createdResp = restTemplate.exchange(
                "/api/v1/admin/games",
                HttpMethod.POST,
                new HttpEntity<>(createReq, bearerHeaders(ADMIN_TOKEN)),
                GameResponse.class
        );
        assertThat(createdResp.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(createdResp.getBody()).isNotNull();
        assertThat(createdResp.getBody().status()).isEqualTo(GameStatus.DRAFT);

        // Populate cache for space-runner, then patch status and verify eviction
        restTemplate.getForEntity("/api/v1/games/space-runner", GameResponse.class);
        assertThat(redisTemplate.hasKey("arcadia:catalog:slug:space-runner")).isTrue();

        ResponseEntity<GameResponse> publishedResp = restTemplate.exchange(
                "/api/v1/admin/games/space-runner/status",
                HttpMethod.PATCH,
                new HttpEntity<>(new UpdateGameStatusRequest(GameStatus.PUBLISHED), bearerHeaders(ADMIN_TOKEN)),
                GameResponse.class
        );
        assertThat(publishedResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(redisTemplate.hasKey("arcadia:catalog:slug:space-runner")).isFalse();

        ResponseEntity<GameResponse> afterPublish = restTemplate.getForEntity("/api/v1/games/space-runner", GameResponse.class);
        assertThat(afterPublish.getBody()).isNotNull();
        assertThat(afterPublish.getBody().status()).isEqualTo(GameStatus.PUBLISHED);
    }

    @Test
    void launchTicketRedeemSucceedsAndRejectsReplayExpiredAndWrongGameSlug() {
        LaunchGameResponse launch = issueTicket("mock-game", PLAYER_TOKEN);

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

    @Test
    void launchRateLimiterRejectsExcessRequestsWith429() {
        for (int i = 0; i < 10; i++) {
            issueTicket("mock-game", RATE_LIMIT_TOKEN);
        }
        ResponseEntity<ProblemDetail> throttled = restTemplate.exchange(
                "/api/v1/games/mock-game/launch",
                HttpMethod.POST,
                new HttpEntity<>(bearerHeaders(RATE_LIMIT_TOKEN)),
                ProblemDetail.class
        );
        assertThat(throttled.getStatusCode()).isEqualTo(HttpStatus.TOO_MANY_REQUESTS);
    }

    @Test
    void kafkaMatchEventIsConsumedIdempotentlyAcrossThreeReplaysAndUpdatesLeaderboardAndDlq() throws Exception {
        // Ensure player exists in platform_db
        ResponseEntity<PlayerProfileResponse> meResp = restTemplate.exchange(
                "/api/v1/players/me",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(PLAYER_TOKEN)),
                PlayerProfileResponse.class
        );
        assertThat(meResp.getBody()).isNotNull();
        UUID playerId = meResp.getBody().playerId();

        UUID duplicateEventId = UUID.randomUUID();
        UUID matchId = UUID.randomUUID();
        GameMatchCompletedEvent validEvent = new GameMatchCompletedEvent(
                duplicateEventId,
                "game.match.completed",
                "1.0",
                Instant.now(),
                "card-war",
                new GameMatchCompletedEvent.Payload(matchId, playerId, "PVE_AI", "WIN", 150, 50, 180)
        );
        String payloadJson = objectMapper.writeValueAsString(validEvent);

        // Publish the EXACT SAME event 3 times to Kafka
        for (int i = 0; i < 3; i++) {
            kafkaTemplate.send("arcadia.game.events.v1", playerId.toString(), payloadJson).get(5, TimeUnit.SECONDS);
        }

        // Wait until processed_events registers the eventId
        long deadline = System.currentTimeMillis() + 10_000L;
        Integer processedCount = 0;
        while (System.currentTimeMillis() < deadline) {
            processedCount = jdbcTemplate.queryForObject(
                    "SELECT COUNT(*) FROM processed_events WHERE event_id = ?",
                    Integer.class,
                    duplicateEventId
            );
            if (processedCount != null && processedCount == 1) {
                break;
            }
            Thread.sleep(100);
        }
        assertThat(processedCount).isEqualTo(1);
        // Allow extra time for the 2nd & 3rd duplicate deliveries to be processed by the listener
        Thread.sleep(500);

        // Verify player activity has ONLY ONE record for matchId
        ResponseEntity<PlayerActivityListResponse> activityResp = restTemplate.exchange(
                "/api/v1/players/me/activity",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(PLAYER_TOKEN)),
                PlayerActivityListResponse.class
        );
        assertThat(activityResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(activityResp.getBody()).isNotNull();
        long matchingActivities = activityResp.getBody().items().stream()
                .filter(a -> a.matchId().equals(matchId))
                .count();
        assertThat(matchingActivities).isEqualTo(1);

        // Verify Redis Sorted Set Leaderboard accumulated 150 ONCE (not 450!)
        ResponseEntity<LeaderboardResponse> lbResp = restTemplate.getForEntity(
                "/api/v1/games/card-war/leaderboard",
                LeaderboardResponse.class
        );
        assertThat(lbResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(lbResp.getBody()).isNotNull();
        assertThat(lbResp.getBody().entries()).hasSize(1);
        assertThat(lbResp.getBody().entries().get(0).playerId()).isEqualTo(playerId);
        assertThat(lbResp.getBody().entries().get(0).totalScore()).isEqualTo(150L);
        assertThat(lbResp.getBody().entries().get(0).matchesPlayed()).isEqualTo(1);
        assertThat(lbResp.getBody().entries().get(0).wins()).isEqualTo(1);

        // Publish poison event (unknown playerId) -> verify retry + routing to DLQ
        Map<String, Object> dlqProps = KafkaTestUtils.consumerProps(
                "test-dlq-verifier-" + UUID.randomUUID(),
                "false",
                embeddedKafkaBroker
        );
        dlqProps.put(ConsumerConfig.AUTO_OFFSET_RESET_CONFIG, "earliest");
        try (Consumer<String, String> dlqConsumer = new DefaultKafkaConsumerFactory<>(
                dlqProps, new StringDeserializer(), new StringDeserializer()
        ).createConsumer()) {
            embeddedKafkaBroker.consumeFromAnEmbeddedTopic(dlqConsumer, "arcadia.game.events.v1.dlq");

            UUID unknownPlayerId = UUID.randomUUID();
            GameMatchCompletedEvent poisonEvent = new GameMatchCompletedEvent(
                    UUID.randomUUID(),
                    "game.match.completed",
                    "1.0",
                    Instant.now(),
                    "card-war",
                    new GameMatchCompletedEvent.Payload(UUID.randomUUID(), unknownPlayerId, "PVE_AI", "LOSS", 20, 10, 90)
            );
            kafkaTemplate.send("arcadia.game.events.v1", unknownPlayerId.toString(), objectMapper.writeValueAsString(poisonEvent))
                    .get(5, TimeUnit.SECONDS);

            ConsumerRecords<String, String> dlqRecords = KafkaTestUtils.getRecords(dlqConsumer, Duration.ofSeconds(10));
            assertThat(dlqRecords.isEmpty()).isFalse();
        }

        // Verify Prometheus metrics endpoint exposes custom & system metrics
        ResponseEntity<String> promResp = restTemplate.getForEntity("/actuator/prometheus", String.class);
        assertThat(promResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(promResp.getBody())
                .contains("arcadia_cache_catalog_requests_total")
                .contains("arcadia_kafka_events_processed_total")
                .contains("hikaricp_connections");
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
