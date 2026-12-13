package com.arcadia.cardwar.session;

import org.springframework.context.annotation.Profile;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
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
    private static final UUID DEFAULT_DEV_ADMIN_ID = UUID.fromString("aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee");

    private final SessionService sessionService;

    public DevSessionController(SessionService sessionService) {
        this.sessionService = sessionService;
    }

    @PostMapping("/dev-login")
    public SessionService.SessionExchangeResponse devLogin(@RequestBody(required = false) DevLoginRequest request) {
        UUID playerId = (request != null && request.playerId() != null) ? request.playerId() : DEFAULT_DEV_PLAYER_ID;
        boolean isDefaultDevAdmin = DEFAULT_DEV_ADMIN_ID.equals(playerId);
        String displayName = (request != null && request.displayName() != null && !request.displayName().isBlank())
                ? request.displayName()
                : (isDefaultDevAdmin ? "Admin" : "LocalDevPlayer");
        List<String> roles = (request != null && request.roles() != null && !request.roles().isEmpty())
                ? request.roles()
                : (isDefaultDevAdmin ? List.of("PLAYER", "ADMIN") : List.of("PLAYER"));
        return sessionService.createDevSession(playerId, displayName, roles);
    }

    public record DevLoginRequest(UUID playerId, String displayName, List<String> roles) {}
}
