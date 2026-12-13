package com.arcadia.platform.modules.identity.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import java.time.Instant;
import java.util.Arrays;
import java.util.List;
import java.util.UUID;

@Entity
@Table(name = "platform_users")
public class PlatformUser {

    @Id
    private UUID id;

    @Column(name = "keycloak_sub", nullable = false, unique = true)
    private UUID keycloakSub;

    @Column(name = "email")
    private String email;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 32)
    private UserStatus status;

    @Column(name = "roles", nullable = false)
    private String roles;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected PlatformUser() {
    }

    public PlatformUser(UUID id, UUID keycloakSub, String email, List<String> roles, Instant now) {
        this.id = id;
        this.keycloakSub = keycloakSub;
        this.email = email;
        this.status = UserStatus.ACTIVE;
        this.roles = joinRoles(roles);
        this.createdAt = now;
        this.updatedAt = now;
    }

    public void syncFromIdp(String email, List<String> roles, Instant now) {
        boolean changed = false;
        if (email != null && !email.equals(this.email)) {
            this.email = email;
            changed = true;
        }
        String joined = joinRoles(roles);
        if (!joined.equals(this.roles)) {
            this.roles = joined;
            changed = true;
        }
        if (changed) {
            this.updatedAt = now;
        }
    }

    public UUID getId() {
        return id;
    }

    public UUID getKeycloakSub() {
        return keycloakSub;
    }

    public String getEmail() {
        return email;
    }

    public UserStatus getStatus() {
        return status;
    }

    public boolean isActive() {
        return status == UserStatus.ACTIVE;
    }

    public List<String> getRoleList() {
        if (roles == null || roles.isBlank()) {
            return List.of("PLAYER");
        }
        return Arrays.stream(roles.split(","))
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .toList();
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    private static String joinRoles(List<String> roles) {
        if (roles == null || roles.isEmpty()) {
            return "PLAYER";
        }
        return String.join(",", roles);
    }
}
