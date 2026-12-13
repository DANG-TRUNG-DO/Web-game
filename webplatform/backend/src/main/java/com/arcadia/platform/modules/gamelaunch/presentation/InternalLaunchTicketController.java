package com.arcadia.platform.modules.gamelaunch.presentation;

import com.arcadia.platform.modules.gamelaunch.application.GameLaunchService;
import com.arcadia.platform.modules.gamelaunch.application.RedeemTicketRequest;
import com.arcadia.platform.modules.gamelaunch.application.RedeemTicketResponse;
import com.arcadia.platform.shared.security.SecurityConfig;
import jakarta.validation.Valid;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/internal/v1/launch-tickets")
public class InternalLaunchTicketController {

    private final GameLaunchService gameLaunchService;

    public InternalLaunchTicketController(GameLaunchService gameLaunchService) {
        this.gameLaunchService = gameLaunchService;
    }

    @PostMapping("/redeem")
    public RedeemTicketResponse redeemLaunchTicket(
            @RequestHeader(SecurityConfig.SERVICE_API_KEY_HEADER) String serviceApiKey,
            @Valid @RequestBody RedeemTicketRequest request
    ) {
        return gameLaunchService.redeemTicket(serviceApiKey, request);
    }
}
