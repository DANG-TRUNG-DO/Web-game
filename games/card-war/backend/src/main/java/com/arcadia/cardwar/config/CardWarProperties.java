package com.arcadia.cardwar.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "cardwar")
public record CardWarProperties(
        Platform platform,
        Jwt jwt
) {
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
}
