package com.arcadia.platform.integration;

import com.arcadia.platform.modules.catalog.application.GameListResponse;
import com.arcadia.platform.modules.catalog.application.GameResponse;
import com.arcadia.platform.modules.gamelaunch.application.LaunchGameResponse;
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
import org.springframework.http.ResponseEntity;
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

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;

/**
 * Failure-Injection Resilience Suite:
 * 1. Stops Redis mid-flight -> verifies Catalog API falls back cleanly to PostgreSQL
 *    and Launch API fails open without crashing.
 * 2. Leaves Kafka unreachable -> verifies core Platform REST APIs remain 100% available.
 */
@SpringBootTest(
        webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT,
        properties = {
                "spring.kafka.bootstrap-servers=localhost:19099",
                "spring.kafka.listener.auto-startup=false",
                "management.tracing.enabled=false"
        }
)
@Testcontainers
class ResilienceIntegrationTest {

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
    static void registerProperties(DynamicPropertyRegistry registry) {
        registry.add("spring.data.redis.host", redis::getHost);
        registry.add("spring.data.redis.port", () -> redis.getMappedPort(6379));
    }

    private static final String PLAYER_TOKEN = "resilience-player-token";
    private static final UUID PLAYER_SUB = UUID.fromString("dddddddd-dddd-4ddd-8ddd-ddddddddddd1");

    @Autowired
    private TestRestTemplate restTemplate;

    @MockitoBean
    private JwtDecoder jwtDecoder;

    @BeforeEach
    void setupJwt() {
        Instant now = Instant.now();
        Jwt jwt = Jwt.withTokenValue(PLAYER_TOKEN)
                .header("alg", "RS256")
                .subject(PLAYER_SUB.toString())
                .claim("preferred_username", "resilience_player")
                .claim("email", "resilience@arcadia.local")
                .claim("realm_access", Map.of("roles", List.of("PLAYER")))
                .issuedAt(now)
                .expiresAt(now.plusSeconds(3600))
                .build();
        when(jwtDecoder.decode(PLAYER_TOKEN)).thenReturn(jwt);
    }

    @Test
    void catalogAndLaunchRemainHealthyWhenRedisStopsAndKafkaIsUnavailable() {
        // Warm cache while Redis is healthy
        ResponseEntity<GameListResponse> warmList = restTemplate.getForEntity("/api/v1/games", GameListResponse.class);
        assertThat(warmList.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(warmList.getBody()).isNotNull();
        assertThat(warmList.getBody().items()).isNotEmpty();

        // Inject failure: kill Redis container
        redis.stop();
        assertThat(redis.isRunning()).isFalse();

        // Catalog list & slug endpoints must gracefully fall back to PostgreSQL
        ResponseEntity<GameListResponse> fallbackList = restTemplate.getForEntity("/api/v1/games", GameListResponse.class);
        assertThat(fallbackList.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(fallbackList.getBody()).isNotNull();
        assertThat(fallbackList.getBody().items()).hasSize(warmList.getBody().items().size());

        ResponseEntity<GameResponse> fallbackDetail = restTemplate.getForEntity("/api/v1/games/mock-game", GameResponse.class);
        assertThat(fallbackDetail.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(fallbackDetail.getBody()).isNotNull();
        assertThat(fallbackDetail.getBody().slug()).isEqualTo("mock-game");

        // Launch endpoint must fail-open on rate limiter and still issue ticket
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(PLAYER_TOKEN);
        ResponseEntity<LaunchGameResponse> launchResp = restTemplate.exchange(
                "/api/v1/games/mock-game/launch",
                HttpMethod.POST,
                new HttpEntity<>(headers),
                LaunchGameResponse.class
        );
        assertThat(launchResp.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(launchResp.getBody()).isNotNull();
        assertThat(launchResp.getBody().ticket()).isNotBlank();
    }
}
