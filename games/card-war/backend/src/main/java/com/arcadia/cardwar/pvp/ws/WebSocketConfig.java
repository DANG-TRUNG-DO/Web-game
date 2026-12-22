package com.arcadia.cardwar.pvp.ws;

import com.arcadia.cardwar.config.CardWarProperties;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;
import org.springframework.web.socket.server.standard.ServletServerContainerFactoryBean;

@Configuration
@EnableWebSocket
public class WebSocketConfig implements WebSocketConfigurer {

    private final PvpWebSocketHandler pvpWebSocketHandler;
    private final CardWarProperties properties;

    public WebSocketConfig(PvpWebSocketHandler pvpWebSocketHandler, CardWarProperties properties) {
        this.pvpWebSocketHandler = pvpWebSocketHandler;
        this.properties = properties;
    }

    @Override
    public void registerWebSocketHandlers(WebSocketHandlerRegistry registry) {
        String[] origins = (properties.pvp() != null
                ? properties.pvp().effectiveAllowedOrigins()
                : java.util.List.of("http://localhost:3000", "http://localhost:3001", "http://localhost:5173", "http://localhost:3098"))
                .toArray(String[]::new);
        registry.addHandler(pvpWebSocketHandler, "/ws/pvp")
                .setAllowedOrigins(origins);
    }

    @Bean
    public ServletServerContainerFactoryBean createWebSocketContainer() {
        int maxBytes = properties.pvp() != null ? properties.pvp().effectiveMaxMessageBytes() : 16384;
        ServletServerContainerFactoryBean container = new ServletServerContainerFactoryBean();
        container.setMaxTextMessageBufferSize(maxBytes);
        container.setMaxBinaryMessageBufferSize(maxBytes);
        return container;
    }
}
