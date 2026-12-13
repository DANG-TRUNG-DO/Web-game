package com.arcadia.cardwar.pvp.ws;

import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;

import java.util.Map;

@Component
public class PvpWebSocketHandler extends TextWebSocketHandler {

    private final PvpMatchCoordinator coordinator;
    private final ObjectMapper objectMapper;

    public PvpWebSocketHandler(PvpMatchCoordinator coordinator, ObjectMapper objectMapper) {
        this.coordinator = coordinator;
        this.objectMapper = objectMapper;
    }

    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        coordinator.onConnected(session);
    }

    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) {
        try {
            Map<String, Object> payload = objectMapper.readValue(message.getPayload(), new TypeReference<>() {});
            coordinator.onMessage(session, payload);
        } catch (Exception ex) {
            coordinator.sendError(session, "INVALID_JSON", "Dữ liệu WebSocket không hợp lệ");
        }
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        coordinator.onDisconnected(session);
    }
}
