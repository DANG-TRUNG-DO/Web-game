package com.arcadia.cardwar.session;

import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/**
 * Local development quick-login endpoint for Godot Editor (LocalDevMode).
 * Active ONLY when spring.profiles.active includes "dev".
 */
@Profile("dev")
@RestController
@RequestMapping("/api/v1/sessions")
public class DevSessionController {

    private static final UUID DEFAULT_DEV_PLAYER_ID = UUID.fromString("11111111-2222-3333-4444-555555555555");

    private final SessionService sessionService;

    public DevSessionController(SessionService sessionService) {
        this.sessionService = sessionService;
    }

    @PostMapping("/dev-login")
    public SessionService.SessionExchangeResponse devLogin(@RequestBody(required = false) DevLoginRequest request) {
        UUID playerId = (request != null && request.playerId() != null) ? request.playerId() : DEFAULT_DEV_PLAYER_ID;
        String displayName = (request != null && request.displayName() != null && !request.displayName().isBlank())
                ? request.displayName()
                : "LocalDevPlayer";
        return sessionService.createDevSession(playerId, displayName);
    }

    public record DevLoginRequest(UUID playerId, String displayName) {}
}
