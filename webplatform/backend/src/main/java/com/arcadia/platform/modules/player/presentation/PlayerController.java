package com.arcadia.platform.modules.player.presentation;

import com.arcadia.platform.modules.player.application.PlayerProfileResponse;
import com.arcadia.platform.modules.player.application.PlayerProfileService;
import com.arcadia.platform.modules.player.application.UpdateProfileRequest;
import com.arcadia.platform.shared.security.CurrentUser;
import jakarta.validation.Valid;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/players")
public class PlayerController {

    private final PlayerProfileService playerProfileService;

    public PlayerController(PlayerProfileService playerProfileService) {
        this.playerProfileService = playerProfileService;
    }

    @GetMapping("/me")
    public PlayerProfileResponse getMyProfile(@AuthenticationPrincipal Jwt jwt) {
        return playerProfileService.getOrCreateMyProfile(CurrentUser.fromJwt(jwt));
    }

    @PutMapping("/me")
    public PlayerProfileResponse updateMyProfile(
            @AuthenticationPrincipal Jwt jwt,
            @Valid @RequestBody UpdateProfileRequest request
    ) {
        return playerProfileService.updateMyProfile(CurrentUser.fromJwt(jwt), request);
    }

    @GetMapping("/{playerId}")
    public PlayerProfileResponse getPublicProfile(@PathVariable UUID playerId) {
        return playerProfileService.getPublicProfile(playerId);
    }
}
