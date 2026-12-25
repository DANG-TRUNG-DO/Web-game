package com.arcadia.cardwar.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.util.List;
import java.util.UUID;

@ConfigurationProperties(prefix = "cardwar")
public record CardWarProperties(
        Platform platform,
        Jwt jwt,
        Pvp pvp,
        Pve pve,
        Kafka kafka
) {
    private static final String GENERATED_NODE_ID = "cardwar-" + UUID.randomUUID().toString().substring(0, 8);

    public record Platform(
            String internalApiUrl,
            String serviceApiKey
    ) {}

    public record Jwt(
            String issuer,
            String audience,
            String secret,
            long ttlSeconds
    ) {}

    public record Pve(
            int minWinSeconds,
            int maxStartsPerWindow,
            int rateLimitWindowSeconds
    ) {
        public int effectiveMinWinSeconds() {
            return Math.max(0, minWinSeconds);
        }

        public int effectiveMaxStartsPerWindow() {
            return maxStartsPerWindow > 0 ? maxStartsPerWindow : 20;
        }

        public int effectiveRateLimitWindowSeconds() {
            return rateLimitWindowSeconds > 0 ? rateLimitWindowSeconds : 300;
        }
    }

    public record Kafka(
            boolean enabled,
            String gameEventsTopic,
            long outboxPollMs
    ) {
        public String effectiveGameEventsTopic() {
            return (gameEventsTopic != null && !gameEventsTopic.isBlank())
                    ? gameEventsTopic
                    : "arcadia.game.events.v1";
        }
    }

    public record Pvp(
            List<String> allowedOrigins,
            int wsMaxMessageBytes,
            int wsRateLimitPerSec,
            String nodeId,
            boolean redisEnabled
    ) {
        public List<String> effectiveAllowedOrigins() {
            return (allowedOrigins != null && !allowedOrigins.isEmpty())
                    ? allowedOrigins
                    : List.of(
                    "http://localhost:3000",
                    "http://localhost:3001",
                    "http://localhost:5173",
                    "http://localhost:3098",
                    "http://127.0.0.1:3001",
                    "http://127.0.0.1:5173",
                    "http://127.0.0.1:3098"
            );
        }

        public int effectiveMaxMessageBytes() {
            return wsMaxMessageBytes > 0 ? wsMaxMessageBytes : 16384;
        }

        public int effectiveRateLimitPerSec() {
            return wsRateLimitPerSec > 0 ? wsRateLimitPerSec : 20;
        }

        public String effectiveNodeId() {
            return (nodeId != null && !nodeId.isBlank()) ? nodeId : GENERATED_NODE_ID;
        }
    }
}
