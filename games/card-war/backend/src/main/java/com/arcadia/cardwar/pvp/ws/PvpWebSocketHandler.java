package com.arcadia.cardwar.pvp.ws;

import com.arcadia.cardwar.config.CardWarProperties;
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
    private final int maxMessageBytes;

    public PvpWebSocketHandler(
            PvpMatchCoordinator coordinator,
            ObjectMapper objectMapper,
            CardWarProperties properties
    ) {
        this.coordinator = coordinator;
        this.objectMapper = objectMapper;
        this.maxMessageBytes = properties.pvp() != null ? properties.pvp().effectiveMaxMessageBytes() : 16384;
    }

    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        coordinator.onConnected(session);
    }

    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) {
        if (message.getPayloadLength() > maxMessageBytes) {
            coordinator.sendError(session, "MESSAGE_TOO_LARGE", "Gói tin vượt quá giới hạn cho phép");
            return;
        }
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
