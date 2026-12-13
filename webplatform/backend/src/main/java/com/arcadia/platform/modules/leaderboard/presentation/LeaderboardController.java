package com.arcadia.platform.modules.leaderboard.presentation;

import com.arcadia.platform.modules.leaderboard.application.LeaderboardResponse;
import com.arcadia.platform.modules.leaderboard.application.LeaderboardService;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/games")
public class LeaderboardController {

    private final LeaderboardService leaderboardService;

    public LeaderboardController(LeaderboardService leaderboardService) {
        this.leaderboardService = leaderboardService;
    }

    @GetMapping("/{slug}/leaderboard")
    public LeaderboardResponse getGameLeaderboard(
            @PathVariable String slug,
            @RequestParam(required = false) Integer limit
    ) {
        return leaderboardService.getLeaderboard(slug, limit);
    }
}
