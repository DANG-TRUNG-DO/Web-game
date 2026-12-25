package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.match.BattleHistoryRepository;
import com.arcadia.cardwar.player.PlayerProvisioningService;
import com.arcadia.cardwar.security.GameJwtService;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.http.HttpEntity;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketHttpHeaders;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.handler.TextWebSocketHandler;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.net.URI;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;

@Testcontainers
@ActiveProfiles("test")
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class PvpIntegrationTest {

    @Container
    @ServiceConnection
    static PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16-alpine");

    @LocalServerPort
    int port;

    @Autowired
    TestRestTemplate rest;

    @Autowired
    PlayerProvisioningService provisioningService;

    @Autowired
    GameJwtService jwtService;

    @Autowired
    PvpRoomRepository roomRepo;

    @Autowired
    BattleHistoryRepository historyRepo;

    @Autowired
    ObjectMapper objectMapper;

    @Test
    void concurrentJoinAllowsOnlyOneGuestAndReturns409ForSecond() throws Exception {
        UUID hostId = UUID.randomUUID();
        UUID guest1Id = UUID.randomUUID();
        UUID guest2Id = UUID.randomUUID();
        provisioningService.ensureProvisioned(hostId, "HostPlayer");
        provisioningService.ensureProvisioned(guest1Id, "GuestOne");
        provisioningService.ensureProvisioned(guest2Id, "GuestTwo");

        String hostJwt = jwtService.issueToken(hostId, "HostPlayer");
        String guest1Jwt = jwtService.issueToken(guest1Id, "GuestOne");
        String guest2Jwt = jwtService.issueToken(guest2Id, "GuestTwo");

        ResponseEntity<Map> createRes = rest.exchange(
                "/api/v1/pvp/rooms",
                HttpMethod.POST,
                new HttpEntity<>(Map.of(), bearerHeaders(hostJwt)),
                Map.class
        );
        assertThat(createRes.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        String roomCode = String.valueOf(createRes.getBody().get("roomCode"));
        assertThat(roomCode).hasSize(6);

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch gate = new CountDownLatch(1);
        Future<ResponseEntity<Map>> f1 = pool.submit(() -> {
            gate.await();
            return rest.exchange(
                    "/api/v1/pvp/rooms/join",
                    HttpMethod.POST,
                    new HttpEntity<>(Map.of("roomCode", roomCode), bearerHeaders(guest1Jwt)),
                    Map.class
            );
        });
        Future<ResponseEntity<Map>> f2 = pool.submit(() -> {
            gate.await();
            return rest.exchange(
                    "/api/v1/pvp/rooms/join",
                    HttpMethod.POST,
                    new HttpEntity<>(Map.of("roomCode", roomCode), bearerHeaders(guest2Jwt)),
                    Map.class
            );
        });
        gate.countDown();

        List<HttpStatus> statuses = List.of(
                HttpStatus.valueOf(f1.get(10, TimeUnit.SECONDS).getStatusCode().value()),
                HttpStatus.valueOf(f2.get(10, TimeUnit.SECONDS).getStatusCode().value())
        );
        pool.shutdownNow();

        assertThat(statuses).containsExactlyInAnyOrder(HttpStatus.OK, HttpStatus.CONFLICT);
    }

    @Test
    void fullWebSocketLobbyCombatAndSurrenderFlow() throws Exception {
        UUID hostId = UUID.randomUUID();
        UUID guestId = UUID.randomUUID();
        provisioningService.ensureProvisioned(hostId, "HostWs");
        provisioningService.ensureProvisioned(guestId, "GuestWs");
        String hostJwt = jwtService.issueToken(hostId, "HostWs");
        String guestJwt = jwtService.issueToken(guestId, "GuestWs");

        ResponseEntity<Map> createRes = rest.exchange(
                "/api/v1/pvp/rooms",
                HttpMethod.POST,
                new HttpEntity<>(Map.of(), bearerHeaders(hostJwt)),
                Map.class
        );
        String roomCode = String.valueOf(createRes.getBody().get("roomCode"));
        UUID roomId = UUID.fromString(String.valueOf(createRes.getBody().get("roomId")));

        ResponseEntity<Map> joinRes = rest.exchange(
                "/api/v1/pvp/rooms/join",
                HttpMethod.POST,
                new HttpEntity<>(Map.of("roomCode", roomCode), bearerHeaders(guestJwt)),
                Map.class
        );
        assertThat(joinRes.getStatusCode()).isEqualTo(HttpStatus.OK);

        BlockingQueue<Map<String, Object>> hostInbox = new LinkedBlockingQueue<>();
        BlockingQueue<Map<String, Object>> guestInbox = new LinkedBlockingQueue<>();

        StandardWebSocketClient wsClient = new StandardWebSocketClient();
        URI uri = URI.create("ws://localhost:" + port + "/ws/pvp");

        WebSocketSession hostWs = wsClient.execute(inboxHandler(hostInbox), new WebSocketHttpHeaders(), uri).get(5, TimeUnit.SECONDS);
        WebSocketSession guestWs = wsClient.execute(inboxHandler(guestInbox), new WebSocketHttpHeaders(), uri).get(5, TimeUnit.SECONDS);

        sendWs(hostWs, Map.of("type", "AUTH", "token", hostJwt, "roomCode", roomCode));
        sendWs(guestWs, Map.of("type", "AUTH", "token", guestJwt, "roomCode", roomCode));

        assertThat(awaitType(hostInbox, "AUTH_OK").get("myTeam")).isEqualTo("HOST");
        assertThat(awaitType(guestInbox, "AUTH_OK").get("myTeam")).isEqualTo("GUEST");

        sendWs(hostWs, Map.of("type", "SET_READY", "ready", true));
        sendWs(guestWs, Map.of("type", "SET_READY", "ready", true));

        Map<String, Object> hostStart = awaitType(hostInbox, "MATCH_STARTED");
        Map<String, Object> guestStart = awaitType(guestInbox, "MATCH_STARTED");
        assertThat(hostStart.get("snapshot")).isNotNull();
        assertThat(guestStart.get("snapshot")).isNotNull();

        // Guest surrenders -> Host wins & both get BattleHistory recorded
        sendWs(guestWs, Map.of("type", "SURRENDER"));
        Map<String, Object> hostEnd = awaitType(hostInbox, "MATCH_ENDED");
        Map<String, Object> guestEnd = awaitType(guestInbox, "MATCH_ENDED");
        assertThat(hostEnd.get("winnerTeam")).isEqualTo("HOST");
        assertThat(guestEnd.get("winnerTeam")).isEqualTo("HOST");

        PvpRoom finalRoom = roomRepo.findById(roomId).orElseThrow();
        assertThat(finalRoom.getStatus()).isEqualTo(PvpRoom.STATUS_FINISHED);
        assertThat(finalRoom.getWinnerPlayerId()).isEqualTo(hostId);

        hostWs.close();
        guestWs.close();
    }

    private TextWebSocketHandler inboxHandler(BlockingQueue<Map<String, Object>> inbox) {
        return new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
                Map<String, Object> parsed = objectMapper.readValue(message.getPayload(), new TypeReference<>() {});
                inbox.add(parsed);
            }
        };
    }

    private void sendWs(WebSocketSession session, Map<String, Object> msg) throws Exception {
        session.sendMessage(new TextMessage(objectMapper.writeValueAsString(msg)));
    }

    private Map<String, Object> awaitType(BlockingQueue<Map<String, Object>> inbox, String expectedType) throws InterruptedException {
        long deadline = System.currentTimeMillis() + 8000;
        while (System.currentTimeMillis() < deadline) {
            Map<String, Object> msg = inbox.poll(500, TimeUnit.MILLISECONDS);
            if (msg != null && expectedType.equals(msg.get("type"))) {
                return msg;
            }
        }
        throw new AssertionError("Timed out waiting for WebSocket message type: " + expectedType);
    }

    private HttpHeaders bearerHeaders(String token) {
        HttpHeaders h = new HttpHeaders();
        h.setBearerAuth(token);
        h.setContentType(MediaType.APPLICATION_JSON);
        return h;
    }
}
