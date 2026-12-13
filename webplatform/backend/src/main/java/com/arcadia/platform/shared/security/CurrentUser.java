package com.arcadia.platform.shared.security;

import com.arcadia.platform.shared.kernel.ApiException;
import org.springframework.security.oauth2.jwt.Jwt;

import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

public record CurrentUser(
        UUID keycloakSub,
        String email,
        String preferredUsername,
        List<String> roles
) {
    public static CurrentUser fromJwt(Jwt jwt) {
        if (jwt == null || jwt.getSubject() == null) {
            throw ApiException.unauthorized("Missing subject claim in token");
        }
        UUID sub;
        try {
            sub = UUID.fromString(jwt.getSubject());
        } catch (IllegalArgumentException e) {
            throw ApiException.unauthorized("Invalid subject UUID in token");
        }

        String email = jwt.getClaimAsString("email");
        String username = jwt.getClaimAsString("preferred_username");
        if (username == null || username.isBlank()) {
            username = (email != null && email.contains("@"))
                    ? email.substring(0, email.indexOf('@'))
                    : "Player-" + sub.toString().substring(0, 8);
        }

        List<String> roles = extractRoles(jwt);
        return new CurrentUser(sub, email, username, roles);
    }

    public static List<String> extractRoles(Jwt jwt) {
        Set<String> roleSet = new LinkedHashSet<>();
        Object realmAccessObj = jwt.getClaim("realm_access");
        if (realmAccessObj instanceof Map<?, ?> realmAccess) {
            Object rolesObj = realmAccess.get("roles");
            if (rolesObj instanceof Collection<?> rawRoles) {
                for (Object role : rawRoles) {
                    if (role instanceof String s && !s.isBlank()) {
                        String upper = s.trim().toUpperCase();
                        if ("PLAYER".equals(upper) || "ADMIN".equals(upper)) {
                            roleSet.add(upper);
                        }
                    }
                }
            }
        }
        if (roleSet.isEmpty()) {
            roleSet.add("PLAYER");
        }
        return List.copyOf(roleSet);
    }
}
