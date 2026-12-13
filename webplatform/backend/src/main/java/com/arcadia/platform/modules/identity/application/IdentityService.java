package com.arcadia.platform.modules.identity.application;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface IdentityService {

    PlatformUserDto ensureUserSynced(UUID keycloakSub, String email, List<String> roles);

    Optional<PlatformUserDto> findById(UUID userId);
}
