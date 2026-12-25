package com.arcadia.cardwar;

import com.github.tomakehurst.wiremock.WireMockServer;
import com.github.tomakehurst.wiremock.core.WireMockConfiguration;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;

import static com.github.tomakehurst.wiremock.client.WireMock.aResponse;
import static com.github.tomakehurst.wiremock.client.WireMock.equalTo;
import static com.github.tomakehurst.wiremock.client.WireMock.matchingJsonPath;
import static com.github.tomakehurst.wiremock.client.WireMock.post;
import static com.github.tomakehurst.wiremock.client.WireMock.urlEqualTo;
import static org.assertj.core.api.Assertions.assertThat;

@Testcontainers
@ActiveProfiles("test")
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class CardWarIntegrationTest {

    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine");

    static WireMockServer wireMock = new WireMockServer(WireMockConfiguration.options().dynamicPort());

    static {
        wireMock.start();
    }

    @DynamicPropertySource
    static void registerProps(DynamicPropertyRegistry registry) {
        registry.add("cardwar.platform.internal-api-url", () -> wireMock.baseUrl());
        registry.add("cardwar.platform.service-api-key", () -> "test-service-key");
    }

    @AfterAll
    static void tearDown() {
        wireMock.stop();
    }

    @Autowired
    private TestRestTemplate restTemplate;

    @BeforeEach
    void resetWireMock() {
        wireMock.resetAll();
    }

    @Test
    void catalogReturnsSeededCreaturesCardsAndStages() {
        ResponseEntity<Map<String, Object>> resp = restTemplate.exchange(
                "/api/v1/catalog",
                HttpMethod.GET,
                null,
                new ParameterizedTypeReference<>() {}
        );
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        Map<String, Object> body = resp.getBody();
        assertThat(body).isNotNull();
        List<Map<String, Object>> seededCreatures = ((List<Map<String, Object>>) body.get("creatures")).stream()
                .filter(c -> !Boolean.TRUE.equals(c.get("isCustom")))
                .toList();
        List<Map<String, Object>> seededCards = ((List<Map<String, Object>>) body.get("cards")).stream()
                .filter(c -> !Boolean.TRUE.equals(c.get("isCustom")))
                .toList();
        assertThat(seededCreatures).hasSize(5);
        assertThat(seededCards).hasSize(20);
        assertThat((List<?>) body.get("stages")).hasSize(3);
    }

    @Test
    void sessionExchangeHandles200AndErrorMappings() {
        UUID playerId = UUID.randomUUID();
        UUID launchId = UUID.randomUUID();

        // 200 OK
        wireMock.stubFor(post(urlEqualTo("/internal/v1/launch-tickets/redeem"))
                .withHeader("X-Service-Api-Key", equalTo("test-service-key"))
                .withRequestBody(matchingJsonPath("$.ticket", equalTo("valid-ticket-12345678")))
                .willReturn(aResponse()
                        .withStatus(200)
                        .withHeader("Content-Type", "application/json")
                        .withBody("""
                                {
                                  "launchId": "%s",
                                  "playerId": "%s",
                                  "displayName": "WireMockPlayer",
                                  "avatarUrl": null,
                                  "roles": ["PLAYER"]
                                }
                                """.formatted(launchId, playerId))));

        ResponseEntity<Map<String, Object>> okResp = exchangeTicket("valid-ticket-12345678", launchId);
        assertThat(okResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(okResp.getBody()).isNotNull();
        assertThat(okResp.getBody().get("accessToken")).asString().isNotBlank();
        assertThat(okResp.getBody().get("playerId")).isEqualTo(playerId.toString());

        // 401 Unauthorized
        stubRedeemError("bad-ticket-12345678", 401);
        assertThat(exchangeTicket("bad-ticket-12345678", launchId).getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);

        // 409 Conflict (replayed ticket)
        stubRedeemError("replayed-ticket-12345678", 409);
        assertThat(exchangeTicket("replayed-ticket-12345678", launchId).getStatusCode()).isEqualTo(HttpStatus.CONFLICT);

        // 410 Gone (expired ticket)
        stubRedeemError("expired-ticket-12345678", 410);
        assertThat(exchangeTicket("expired-ticket-12345678", launchId).getStatusCode()).isEqualTo(HttpStatus.GONE);
    }

    @Test
    void concurrentDeckUpdateEnforcesOptimisticLocking() throws Exception {
        String jwt = loginViaWireMock(UUID.randomUUID(), "DeckTester");

        // Fetch initial player state & deck
        Map<String, Object> state = getPlayerState(jwt);
        List<Map<String, Object>> decks = (List<Map<String, Object>>) state.get("decks");
        assertThat(decks).hasSize(1);
        Map<String, Object> deck = decks.get(0);
        String deckId = String.valueOf(deck.get("id"));
        long initialVersion = ((Number) deck.get("version")).longValue();

        List<String> validCreatures = List.of("corn_knight", "flame_imp", "plains_pup");
        List<String> validCards = List.of(
                "atk_claw_swipe", "atk_claw_swipe", "atk_claw_swipe",
                "atk_corn_smash", "atk_corn_smash",
                "spl_fireball", "spl_fireball",
                "spl_zap_bolt", "spl_zap_bolt",
                "buf_honey_heal", "buf_honey_heal",
                "buf_bark_shield", "buf_bark_shield",
                "buf_battle_cry", "buf_tactical_prep"
        );

        // First test validation error (>3 copies / wrong count)
        Map<String, Object> invalidPayload = Map.of(
                "name", "Invalid Deck",
                "creatureCodes", validCreatures,
                "cardCodes", List.of("atk_claw_swipe"),
                "version", initialVersion
        );
        ResponseEntity<Map<String, Object>> badResp = putDeck(jwt, deckId, invalidPayload);
        assertThat(badResp.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);

        // Now fire 2 concurrent updates with the exact same initialVersion
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch ready = new CountDownLatch(2);
        CountDownLatch go = new CountDownLatch(1);

        List<Future<HttpStatus>> futures = new ArrayList<>();
        for (int i = 0; i < 2; i++) {
            final String newName = "Concurrent Deck " + i;
            futures.add(pool.submit(() -> {
                ready.countDown();
                go.await();
                Map<String, Object> payload = Map.of(
                        "name", newName,
                        "creatureCodes", validCreatures,
                        "cardCodes", validCards,
                        "version", initialVersion
                );
                return HttpStatus.valueOf(putDeck(jwt, deckId, payload).getStatusCode().value());
            }));
        }

        ready.await();
        go.countDown();

        List<HttpStatus> statuses = List.of(futures.get(0).get(), futures.get(1).get());
        pool.shutdown();

        assertThat(statuses).containsExactlyInAnyOrder(HttpStatus.OK, HttpStatus.CONFLICT);

        // Verify decks with > 15 cards (e.g., 18 cards) are accepted
        Map<String, Object> refreshed = getPlayerState(jwt);
        long latestVersion = ((Number) ((List<Map<String, Object>>) refreshed.get("decks")).get(0).get("version")).longValue();
        List<String> largerDeckCards = new ArrayList<>(validCards);
        largerDeckCards.addAll(List.of("mon_corn_knight", "mon_flame_imp", "mon_plains_pup"));
        ResponseEntity<Map<String, Object>> largerResp = putDeck(jwt, deckId, Map.of(
                "name", "Expanded 18-Card Deck",
                "creatureCodes", validCreatures,
                "cardCodes", largerDeckCards,
                "version", latestVersion
        ));
        assertThat(largerResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat((List<?>) largerResp.getBody().get("cardCodes")).hasSize(18);
    }

    @Test
    void matchCompleteEnforcesIdempotencyLevelUpAndCursorHistory() {
        String jwt = loginViaWireMock(UUID.randomUUID(), "MatchTester");
        Map<String, Object> state = getPlayerState(jwt);
        String deckId = String.valueOf(((List<Map<String, Object>>) state.get("decks")).get(0).get("id"));
        int initialGold = ((Number) state.get("gold")).intValue();

        UUID idemKey1 = UUID.randomUUID();
        String matchSessionId1 = startMatch(jwt, "stage_novice", deckId);
        Map<String, Object> noviceWin = Map.of(
                "matchSessionId", matchSessionId1,
                "stageCode", "stage_novice",
                "deckId", deckId,
                "result", "WIN",
                "durationSeconds", 45
        );

        // Submit twice with the SAME Idempotency-Key -> reward must be granted strictly ONCE
        ResponseEntity<Map<String, Object>> first = completeMatch(jwt, idemKey1, noviceWin);
        ResponseEntity<Map<String, Object>> duplicate = completeMatch(jwt, idemKey1, noviceWin);

        assertThat(first.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(duplicate.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(duplicate.getBody().get("matchId")).isEqualTo(first.getBody().get("matchId"));
        assertThat(((Number) first.getBody().get("totalGold")).intValue()).isEqualTo(initialGold + 30);
        assertThat(((Number) duplicate.getBody().get("totalGold")).intValue()).isEqualTo(initialGold + 30);

        // Submit Boss WIN (150 EXP) with new Idempotency-Key -> should level up to Level 2
        UUID idemKey2 = UUID.randomUUID();
        String matchSessionId2 = startMatch(jwt, "stage_boss", deckId);
        Map<String, Object> bossWin = Map.of(
                "matchSessionId", matchSessionId2,
                "stageCode", "stage_boss",
                "deckId", deckId,
                "result", "WIN",
                "durationSeconds", 60
        );
        ResponseEntity<Map<String, Object>> second = completeMatch(jwt, idemKey2, bossWin);
        assertThat(second.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(((Number) second.getBody().get("newLevel")).intValue()).isGreaterThanOrEqualTo(2);

        Map<String, Object> updatedState = getPlayerState(jwt);
        List<Map<String, Object>> creatures = (List<Map<String, Object>>) updatedState.get("creatures");
        assertThat(creatures.stream().map(c -> c.get("creatureCode"))).contains("swamp_toad");

        // Verify cursor pagination on GET /api/v1/player/matches?limit=1
        ResponseEntity<Map<String, Object>> page1 = restTemplate.exchange(
                "/api/v1/player/matches?limit=1",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(jwt)),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(page1.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat((List<?>) page1.getBody().get("items")).hasSize(1);
        String nextCursor = (String) page1.getBody().get("nextCursor");
        assertThat(nextCursor).isNotBlank();

        ResponseEntity<Map<String, Object>> page2 = restTemplate.exchange(
                "/api/v1/player/matches?limit=1&cursor=" + nextCursor,
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(jwt)),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(page2.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat((List<?>) page2.getBody().get("items")).hasSize(1);
        assertThat(page2.getBody().get("nextCursor")).isNull();
    }

    @Test
    void onlyAdminCanCreateAndEditCardsAndOtherPlayersReceiveUpdates() {
        UUID adminId = UUID.randomUUID();
        UUID existingPlayerId = UUID.randomUUID();
        String adminJwt = loginViaWireMock(adminId, "AdminUser", List.of("PLAYER", "ADMIN"));
        String existingPlayerJwt = loginViaWireMock(existingPlayerId, "ExistingPlayer", List.of("PLAYER"));

        // Ensure existingPlayer is provisioned BEFORE admin creates the card
        Map<String, Object> existingInitial = getPlayerState(existingPlayerJwt);
        assertThat(existingInitial.get("roles")).isEqualTo(List.of("PLAYER"));

        Map<String, Object> createPayload = Map.of(
                "code", "mon_sky_phoenix",
                "name", "Phượng Hoàng Bầu Trời",
                "cardType", "CREATURE",
                "power", 14,
                "rarity", "HUYỀN THOẠI",
                "artworkKey", "mon_sky_phoenix",
                "description", "Thẻ do Admin tạo.",
                "effect", Map.of("target", "EMPTY_LAND"),
                "creature", Map.ofEntries(
                        Map.entry("code", "sky_phoenix"),
                        Map.entry("name", "Phượng Hoàng Bầu Trời"),
                        Map.entry("faction", "LỬA"),
                        Map.entry("baseHp", 46),
                        Map.entry("baseAtk", 14),
                        Map.entry("baseDef", 3),
                        Map.entry("rarity", "HUYỀN THOẠI"),
                        Map.entry("spriteKey", "flame_drake"),
                        Map.entry("passiveCode", "PYRO_SCALE"),
                        Map.entry("passiveName", "Vảy Rồng Lửa"),
                        Map.entry("passiveDescription", "Miễn nhiễm hiệu ứng"),
                        Map.entry("skillCode", "DRAGON_ROAR"),
                        Map.entry("skillName", "Long Hống"),
                        Map.entry("skillDescription", "Gây 6 ST toàn bộ địch"),
                        Map.entry("skillCondition", "ONCE_PER_MATCH")
                )
        );

        // 1. Non-admin player MUST be rejected with 403 Forbidden
        HttpHeaders playerHeaders = bearerHeaders(existingPlayerJwt);
        playerHeaders.setContentType(MediaType.APPLICATION_JSON);
        ResponseEntity<Map<String, Object>> playerCreateResp = restTemplate.exchange(
                "/api/v1/admin/cards",
                HttpMethod.POST,
                new HttpEntity<>(createPayload, playerHeaders),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(playerCreateResp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);

        ResponseEntity<Map<String, Object>> playerEditResp = restTemplate.exchange(
                "/api/v1/admin/cards/spl_fireball",
                HttpMethod.PUT,
                new HttpEntity<>(Map.of("code", "spl_fireball", "name", "Hacked", "cardType", "SPELL", "power", 99), playerHeaders),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(playerEditResp.getStatusCode()).isEqualTo(HttpStatus.FORBIDDEN);

        // 2. Admin creates the new card -> 201 Created
        HttpHeaders adminHeaders = bearerHeaders(adminJwt);
        adminHeaders.setContentType(MediaType.APPLICATION_JSON);
        ResponseEntity<Map<String, Object>> adminCreateResp = restTemplate.exchange(
                "/api/v1/admin/cards",
                HttpMethod.POST,
                new HttpEntity<>(createPayload, adminHeaders),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(adminCreateResp.getStatusCode()).isEqualTo(HttpStatus.CREATED);

        // 3. Admin edits the created card -> 200 OK
        Map<String, Object> updatePayload = new java.util.LinkedHashMap<>(createPayload);
        updatePayload.put("name", "Phượng Hoàng Tối Thượng");
        updatePayload.put("power", 16);
        ResponseEntity<Map<String, Object>> adminUpdateResp = restTemplate.exchange(
                "/api/v1/admin/cards/mon_sky_phoenix",
                HttpMethod.PUT,
                new HttpEntity<>(updatePayload, adminHeaders),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(adminUpdateResp.getStatusCode()).isEqualTo(HttpStatus.OK);

        // 4. Catalog reflects the created & updated card for all players
        ResponseEntity<Map<String, Object>> catalogResp = restTemplate.exchange(
                "/api/v1/catalog",
                HttpMethod.GET,
                null,
                new ParameterizedTypeReference<>() {}
        );
        assertThat(catalogResp.getStatusCode()).isEqualTo(HttpStatus.OK);
        List<Map<String, Object>> catalogCards = (List<Map<String, Object>>) catalogResp.getBody().get("cards");
        Map<String, Object> phoenixCard = catalogCards.stream()
                .filter(c -> "mon_sky_phoenix".equals(c.get("code")))
                .findFirst()
                .orElseThrow();
        assertThat(phoenixCard.get("name")).isEqualTo("Phượng Hoàng Tối Thượng");
        assertThat(((Number) phoenixCard.get("power")).intValue()).isEqualTo(16);
        assertThat(phoenixCard.get("isCustom")).isEqualTo(true);

        // 5. Existing player AND newly logged-in player both own the new card & creature
        Map<String, Object> existingRefreshed = getPlayerState(existingPlayerJwt);
        List<Map<String, Object>> existingCards = (List<Map<String, Object>>) existingRefreshed.get("cards");
        assertThat(existingCards.stream().map(c -> c.get("cardCode"))).contains("mon_sky_phoenix");

        String newPlayerJwt = loginViaWireMock(UUID.randomUUID(), "NewPlayer", List.of("PLAYER"));
        Map<String, Object> newPlayerState = getPlayerState(newPlayerJwt);
        List<Map<String, Object>> newPlayerCards = (List<Map<String, Object>>) newPlayerState.get("cards");
        assertThat(newPlayerCards.stream().map(c -> c.get("cardCode"))).contains("mon_sky_phoenix");
        List<Map<String, Object>> newPlayerCreatures = (List<Map<String, Object>>) newPlayerState.get("creatures");
        assertThat(newPlayerCreatures.stream().map(c -> c.get("creatureCode"))).contains("sky_phoenix");
    }

    private void stubRedeemError(String ticket, int status) {
        wireMock.stubFor(post(urlEqualTo("/internal/v1/launch-tickets/redeem"))
                .withRequestBody(matchingJsonPath("$.ticket", equalTo(ticket)))
                .willReturn(aResponse().withStatus(status).withHeader("Content-Type", "application/problem+json")
                        .withBody("{\"status\":" + status + "}")));
    }

    private String loginViaWireMock(UUID playerId, String displayName) {
        return loginViaWireMock(playerId, displayName, List.of("PLAYER"));
    }

    private String loginViaWireMock(UUID playerId, String displayName, List<String> roles) {
        String ticket = "ticket-" + UUID.randomUUID();
        UUID launchId = UUID.randomUUID();
        String rolesJson = roles.stream().map(r -> "\"" + r + "\"").collect(java.util.stream.Collectors.joining(", "));
        wireMock.stubFor(post(urlEqualTo("/internal/v1/launch-tickets/redeem"))
                .withRequestBody(matchingJsonPath("$.ticket", equalTo(ticket)))
                .willReturn(aResponse()
                        .withStatus(200)
                        .withHeader("Content-Type", "application/json")
                        .withBody("""
                                {
                                  "launchId": "%s",
                                  "playerId": "%s",
                                  "displayName": "%s",
                                  "avatarUrl": null,
                                  "roles": [%s]
                                }
                                """.formatted(launchId, playerId, displayName, rolesJson))));
        ResponseEntity<Map<String, Object>> resp = exchangeTicket(ticket, launchId);
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        return String.valueOf(resp.getBody().get("accessToken"));
    }

    private ResponseEntity<Map<String, Object>> exchangeTicket(String ticket, UUID launchId) {
        return restTemplate.exchange(
                "/api/v1/sessions/exchange",
                HttpMethod.POST,
                new HttpEntity<>(Map.of("ticket", ticket, "launchId", launchId.toString())),
                new ParameterizedTypeReference<>() {}
        );
    }

    private Map<String, Object> getPlayerState(String jwt) {
        ResponseEntity<Map<String, Object>> resp = restTemplate.exchange(
                "/api/v1/player/state",
                HttpMethod.GET,
                new HttpEntity<>(bearerHeaders(jwt)),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        return resp.getBody();
    }

    private ResponseEntity<Map<String, Object>> putDeck(String jwt, String deckId, Map<String, Object> body) {
        HttpHeaders headers = bearerHeaders(jwt);
        headers.setContentType(MediaType.APPLICATION_JSON);
        return restTemplate.exchange(
                "/api/v1/player/decks/" + deckId,
                HttpMethod.PUT,
                new HttpEntity<>(body, headers),
                new ParameterizedTypeReference<>() {}
        );
    }

    private String startMatch(String jwt, String stageCode, String deckId) {
        HttpHeaders headers = bearerHeaders(jwt);
        headers.setContentType(MediaType.APPLICATION_JSON);
        ResponseEntity<Map<String, Object>> resp = restTemplate.exchange(
                "/api/v1/matches/start",
                HttpMethod.POST,
                new HttpEntity<>(Map.of("stageCode", stageCode, "deckId", deckId), headers),
                new ParameterizedTypeReference<>() {}
        );
        assertThat(resp.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(resp.getBody()).isNotNull();
        return String.valueOf(resp.getBody().get("matchSessionId"));
    }

    private ResponseEntity<Map<String, Object>> completeMatch(String jwt, UUID idempotencyKey, Map<String, Object> body) {
        HttpHeaders headers = bearerHeaders(jwt);
        headers.setContentType(MediaType.APPLICATION_JSON);
        headers.set("Idempotency-Key", idempotencyKey.toString());
        return restTemplate.exchange(
                "/api/v1/matches/complete",
                HttpMethod.POST,
                new HttpEntity<>(body, headers),
                new ParameterizedTypeReference<>() {}
        );
    }

    private HttpHeaders bearerHeaders(String jwt) {
        HttpHeaders headers = new HttpHeaders();
        headers.setBearerAuth(jwt);
        return headers;
    }
}
