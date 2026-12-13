package com.arcadia.platform.modules.player.application;

import com.arcadia.platform.modules.identity.application.IdentityService;
import com.arcadia.platform.modules.identity.application.PlatformUserDto;
import com.arcadia.platform.modules.player.domain.PlayerProfile;
import com.arcadia.platform.modules.player.infrastructure.PlayerProfileRepository;
import com.arcadia.platform.shared.kernel.ApiException;
import com.arcadia.platform.shared.security.CurrentUser;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;

@Service
public class PlayerProfileService implements PlayerLookupService {

    private final IdentityService identityService;
    private final PlayerProfileRepository profileRepository;

    public PlayerProfileService(
            IdentityService identityService,
            PlayerProfileRepository profileRepository
    ) {
        this.identityService = identityService;
        this.profileRepository = profileRepository;
    }

    @Transactional
    public PlayerProfileResponse getOrCreateMyProfile(CurrentUser currentUser) {
        PlatformUserDto user = identityService.ensureUserSynced(
                currentUser.keycloakSub(),
                currentUser.email(),
                currentUser.roles()
        );
        PlayerProfile profile = findOrProvisionProfile(user.id(), currentUser.preferredUsername());
        return toResponse(profile, user.roles());
    }

    @Transactional
    public PlayerProfileResponse updateMyProfile(CurrentUser currentUser, UpdateProfileRequest request) {
        PlatformUserDto user = identityService.ensureUserSynced(
                currentUser.keycloakSub(),
                currentUser.email(),
                currentUser.roles()
        );
        PlayerProfile profile = findOrProvisionProfile(user.id(), currentUser.preferredUsername());
        String normalizedAvatar = (request.avatarUrl() == null || request.avatarUrl().isBlank())
                ? null
                : request.avatarUrl().trim();
        String normalizedBio = (request.bio() == null || request.bio().isBlank())
                ? null
                : request.bio().trim();
        profile.update(request.displayName().trim(), normalizedAvatar, normalizedBio, Instant.now());
        PlayerProfile saved = profileRepository.save(profile);
        return toResponse(saved, user.roles());
    }

    @Transactional(readOnly = true)
    public PlayerProfileResponse getPublicProfile(UUID playerId) {
        PlayerProfile profile = profileRepository.findById(playerId)
                .orElseThrow(() -> ApiException.notFound("Player profile not found: " + playerId));
        PlatformUserDto user = identityService.findById(playerId)
                .orElseThrow(() -> ApiException.notFound("Player not found: " + playerId));
        return toResponse(profile, user.roles());
    }

    @Override
    @Transactional(readOnly = true)
    public Optional<PlayerSummaryDto> findPlayerSummary(UUID playerId) {
        return profileRepository.findById(playerId)
                .map(p -> new PlayerSummaryDto(p.getPlayerId(), p.getDisplayName(), p.getAvatarUrl()));
    }

    @Override
    @Transactional
    public PlayerSummaryDto ensurePlayerProvisioned(CurrentUser currentUser) {
        PlatformUserDto user = identityService.ensureUserSynced(
                currentUser.keycloakSub(),
                currentUser.email(),
                currentUser.roles()
        );
        PlayerProfile profile = findOrProvisionProfile(user.id(), currentUser.preferredUsername());
        return new PlayerSummaryDto(profile.getPlayerId(), profile.getDisplayName(), profile.getAvatarUrl());
    }

    private PlayerProfile findOrProvisionProfile(UUID playerId, String defaultDisplayName) {
        Optional<PlayerProfile> existing = profileRepository.findById(playerId);
        if (existing.isPresent()) {
            return existing.get();
        }
        String sanitizedName = sanitizeDefaultName(defaultDisplayName);
        try {
            return profileRepository.saveAndFlush(new PlayerProfile(playerId, sanitizedName, Instant.now()));
        } catch (DataIntegrityViolationException race) {
            return profileRepository.findById(playerId).orElseThrow(() -> race);
        }
    }

    private String sanitizeDefaultName(String raw) {
        String cleaned = (raw == null ? "Player" : raw.replaceAll("[<>\"']", "").trim());
        if (cleaned.length() < 2) {
            cleaned = "Player";
        }
        if (cleaned.length() > 32) {
            cleaned = cleaned.substring(0, 32);
        }
        return cleaned;
    }

    private PlayerProfileResponse toResponse(PlayerProfile profile, java.util.List<String> roles) {
        return new PlayerProfileResponse(
                profile.getPlayerId(),
                profile.getDisplayName(),
                profile.getAvatarUrl(),
                profile.getBio(),
                roles
        );
    }
}
