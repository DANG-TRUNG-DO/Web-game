package com.arcadia.platform.modules.activity.presentation;

import com.arcadia.platform.modules.activity.application.ActivityService;
import com.arcadia.platform.modules.activity.application.PlayerActivityListResponse;
import com.arcadia.platform.shared.security.CurrentUser;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/players/me")
public class PlayerActivityController {

    private final ActivityService activityService;

    public PlayerActivityController(ActivityService activityService) {
        this.activityService = activityService;
    }

    @GetMapping("/activity")
    public PlayerActivityListResponse getMyActivity(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Integer limit
    ) {
        return activityService.getMyActivity(CurrentUser.fromJwt(jwt), limit);
    }
}
