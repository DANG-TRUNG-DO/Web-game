package com.arcadia.cardwar.security;

import java.util.List;
import java.util.UUID;

public record GamePrincipal(
        UUID playerId,
        String displayName,
        List<String> roles
) {
    public boolean isAdmin() {
        return roles != null && roles.stream().anyMatch(r -> "ADMIN".equalsIgnoreCase(r));
    }
}
