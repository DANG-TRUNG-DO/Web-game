package com.arcadia.cardwar.pvp.ws;

import org.springframework.context.annotation.Configuration;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;

@Configuration
@EnableWebSocket
public class WebSocketConfig implements WebSocketConfigurer {

    private final PvpWebSocketHandler pvpWebSocketHandler;

    public WebSocketConfig(PvpWebSocketHandler pvpWebSocketHandler) {
        this.pvpWebSocketHandler = pvpWebSocketHandler;
    }

    @Override
    public void registerWebSocketHandlers(WebSocketHandlerRegistry registry) {
        registry.addHandler(pvpWebSocketHandler, "/ws/pvp")
                .setAllowedOrigins(
                        "http://localhost:3000",
                        "http://localhost:3001",
                        "http://localhost:5173",
                        "http://localhost:3098",
                        "http://127.0.0.1:3001",
                        "http://127.0.0.1:5173",
                        "http://127.0.0.1:3098"
                );
    }
}
