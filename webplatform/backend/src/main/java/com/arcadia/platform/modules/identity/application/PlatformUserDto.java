package com.arcadia.platform.modules.identity.application;

import java.util.List;
import java.util.UUID;

public record PlatformUserDto(
        UUID id,
        UUID keycloakSub,
        String email,
        String status,
        List<String> roles,
        boolean active
) {
}
