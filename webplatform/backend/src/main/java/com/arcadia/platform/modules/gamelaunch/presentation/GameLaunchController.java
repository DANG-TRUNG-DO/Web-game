package com.arcadia.platform.modules.gamelaunch.presentation;

import com.arcadia.platform.modules.gamelaunch.application.GameLaunchService;
import com.arcadia.platform.modules.gamelaunch.application.LaunchGameResponse;
import com.arcadia.platform.shared.security.CurrentUser;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/games")
public class GameLaunchController {

    private final GameLaunchService gameLaunchService;

    public GameLaunchController(GameLaunchService gameLaunchService) {
        this.gameLaunchService = gameLaunchService;
    }

    @PostMapping("/{slug}/launch")
    @ResponseStatus(HttpStatus.CREATED)
    public LaunchGameResponse launchGame(
            @PathVariable String slug,
            @AuthenticationPrincipal Jwt jwt
    ) {
        return gameLaunchService.issueLaunchTicket(slug, CurrentUser.fromJwt(jwt));
    }
}
