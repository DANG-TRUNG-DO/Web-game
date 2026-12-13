package com.arcadia.platform.modules.identity.infrastructure;

import com.arcadia.platform.modules.identity.domain.PlatformUser;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface PlatformUserRepository extends JpaRepository<PlatformUser, UUID> {
    Optional<PlatformUser> findByKeycloakSub(UUID keycloakSub);
}
