package com.arcadia.platform.modules.identity.application;

import com.arcadia.platform.modules.identity.domain.PlatformUser;
import com.arcadia.platform.modules.identity.infrastructure.PlatformUserRepository;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Service
public class IdentityServiceImpl implements IdentityService {

    private final PlatformUserRepository userRepository;

    public IdentityServiceImpl(PlatformUserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @Override
    @Transactional
    public PlatformUserDto ensureUserSynced(UUID keycloakSub, String email, List<String> roles) {
        Instant now = Instant.now();
        Optional<PlatformUser> existing = userRepository.findByKeycloakSub(keycloakSub);
        if (existing.isPresent()) {
            PlatformUser user = existing.get();
            user.syncFromIdp(email, roles, now);
            return toDto(userRepository.save(user));
        }

        String joinedRoles = (roles == null || roles.isEmpty()) ? "PLAYER" : String.join(",", roles);
        userRepository.insertIfAbsent(UUID.randomUUID(), keycloakSub, email, joinedRoles, now);
        PlatformUser user = userRepository.findByKeycloakSub(keycloakSub)
                .orElseThrow(() -> new IllegalStateException("Failed to provision platform user for sub: " + keycloakSub));
        user.syncFromIdp(email, roles, now);
        return toDto(userRepository.save(user));
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<PlatformUserDto> findById(UUID userId) {
        return userRepository.findById(userId).map(this::toDto);
    }

    private PlatformUserDto toDto(PlatformUser user) {
        return new PlatformUserDto(
                user.getId(),
                user.getKeycloakSub(),
                user.getEmail(),
                user.getStatus().name(),
                user.getRoleList(),
                user.isActive()
        );
    }
}
