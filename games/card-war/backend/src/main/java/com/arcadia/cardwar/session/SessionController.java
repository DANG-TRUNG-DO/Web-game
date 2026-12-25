package com.arcadia.cardwar.session;

import com.arcadia.cardwar.security.GamePrincipal;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/sessions")
public class SessionController {

    private final SessionService sessionService;

    public SessionController(SessionService sessionService) {
        this.sessionService = sessionService;
    }

    @PostMapping("/exchange")
    public SessionService.SessionExchangeResponse exchange(@Valid @RequestBody ExchangeRequest request) {
        return sessionService.exchangeTicket(request.ticket());
    }

    @PostMapping("/refresh")
    public SessionService.SessionExchangeResponse refresh(@AuthenticationPrincipal GamePrincipal principal) {
        return sessionService.refreshSession(principal);
    }

    public record ExchangeRequest(
            @NotBlank String ticket,
            @NotNull UUID launchId
    ) {}
}
