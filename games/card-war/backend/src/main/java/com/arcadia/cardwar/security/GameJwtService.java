package com.arcadia.cardwar.security;

import com.arcadia.cardwar.config.CardWarProperties;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.stereotype.Service;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Instant;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Service
public class GameJwtService {

    private static final String HMAC_ALG = "HmacSHA256";
    private static final Base64.Encoder B64_ENC = Base64.getUrlEncoder().withoutPadding();
    private static final Base64.Decoder B64_DEC = Base64.getUrlDecoder();

    private final CardWarProperties.Jwt jwtProps;
    private final ObjectMapper objectMapper;

    public GameJwtService(CardWarProperties properties, ObjectMapper objectMapper) {
        this.jwtProps = properties.jwt();
        this.objectMapper = objectMapper;
    }

    public String issueToken(UUID playerId, String displayName) {
        try {
            long now = Instant.now().getEpochSecond();
            long exp = now + jwtProps.ttlSeconds();

            Map<String, Object> header = Map.of("alg", "HS256", "typ", "JWT");
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("iss", jwtProps.issuer());
            payload.put("aud", jwtProps.audience());
            payload.put("sub", playerId.toString());
            payload.put("name", displayName);
            payload.put("iat", now);
            payload.put("exp", exp);

            String encodedHeader = B64_ENC.encodeToString(objectMapper.writeValueAsBytes(header));
            String encodedPayload = B64_ENC.encodeToString(objectMapper.writeValueAsBytes(payload));
            String signingInput = encodedHeader + "." + encodedPayload;
            String signature = B64_ENC.encodeToString(sign(signingInput));
            return signingInput + "." + signature;
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to issue Game-Scoped JWT", ex);
        }
    }

    public Optional<GamePrincipal> verify(String token) {
        if (token == null || token.isBlank()) {
            return Optional.empty();
        }
        String[] parts = token.split("\\.");
        if (parts.length != 3) {
            return Optional.empty();
        }
        try {
            String signingInput = parts[0] + "." + parts[1];
            byte[] expectedSig = sign(signingInput);
            byte[] providedSig = B64_DEC.decode(parts[2]);
            if (!MessageDigest.isEqual(expectedSig, providedSig)) {
                return Optional.empty();
            }

            byte[] payloadBytes = B64_DEC.decode(parts[1]);
            Map<String, Object> claims = objectMapper.readValue(payloadBytes, new TypeReference<>() {});

            if (!jwtProps.issuer().equals(claims.get("iss"))) {
                return Optional.empty();
            }
            if (!jwtProps.audience().equals(claims.get("aud"))) {
                return Optional.empty();
            }

            Object expObj = claims.get("exp");
            long exp = expObj instanceof Number n ? n.longValue() : 0L;
            if (Instant.now().getEpochSecond() >= exp) {
                return Optional.empty();
            }

            UUID playerId = UUID.fromString(String.valueOf(claims.get("sub")));
            String displayName = String.valueOf(claims.getOrDefault("name", "Player"));
            return Optional.of(new GamePrincipal(playerId, displayName));
        } catch (Exception ex) {
            return Optional.empty();
        }
    }

    public long ttlSeconds() {
        return jwtProps.ttlSeconds();
    }

    private byte[] sign(String input) throws Exception {
        Mac mac = Mac.getInstance(HMAC_ALG);
        SecretKeySpec keySpec = new SecretKeySpec(jwtProps.secret().getBytes(StandardCharsets.UTF_8), HMAC_ALG);
        mac.init(keySpec);
        return mac.doFinal(input.getBytes(StandardCharsets.UTF_8));
    }
}
