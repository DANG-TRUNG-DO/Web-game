package com.arcadia.cardwar.match;

import com.arcadia.cardwar.security.GamePrincipal;
import jakarta.validation.Valid;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1")
public class MatchController {

    private final MatchService matchService;

    public MatchController(MatchService matchService) {
        this.matchService = matchService;
    }

    @PostMapping("/matches/start")
    public MatchService.StartMatchResponse startMatch(
            @AuthenticationPrincipal GamePrincipal principal,
            @Valid @RequestBody MatchService.StartMatchRequest request
    ) {
        return matchService.startMatch(principal.playerId(), request);
    }

    @PostMapping("/matches/complete")
    public MatchService.CompleteMatchResponse completeMatch(
            @AuthenticationPrincipal GamePrincipal principal,
            @RequestHeader("Idempotency-Key") UUID idempotencyKey,
            @Valid @RequestBody MatchService.CompleteMatchRequest request
    ) {
        return matchService.completeMatch(principal.playerId(), idempotencyKey, request);
    }

    @GetMapping("/player/matches")
    public MatchService.MatchHistoryPage listMatches(
            @AuthenticationPrincipal GamePrincipal principal,
            @RequestParam(required = false) String cursor,
            @RequestParam(defaultValue = "20") int limit
    ) {
        return matchService.listMatches(principal.playerId(), cursor, limit);
    }
}
