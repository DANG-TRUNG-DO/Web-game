package com.arcadia.platform.modules.identity.infrastructure;

import com.arcadia.platform.modules.identity.domain.PlatformUser;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

public interface PlatformUserRepository extends JpaRepository<PlatformUser, UUID> {
    Optional<PlatformUser> findByKeycloakSub(UUID keycloakSub);

    @Modifying
    @Query(
            value = """
                    INSERT INTO platform_users (id, keycloak_sub, email, status, roles, created_at, updated_at)
                    VALUES (:id, :keycloakSub, :email, 'ACTIVE', :roles, :now, :now)
                    ON CONFLICT (keycloak_sub) DO NOTHING
                    """,
            nativeQuery = true
    )
    void insertIfAbsent(
            @Param("id") UUID id,
            @Param("keycloakSub") UUID keycloakSub,
            @Param("email") String email,
            @Param("roles") String roles,
            @Param("now") Instant now
    );
}
