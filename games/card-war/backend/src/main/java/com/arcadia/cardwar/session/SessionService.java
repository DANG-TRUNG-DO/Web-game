package com.arcadia.cardwar.session;

import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProvisioningService;
import com.arcadia.cardwar.security.GameJwtService;
import org.springframework.stereotype.Service;

import java.util.UUID;

@Service
public class SessionService {

    private final PlatformRedeemClient redeemClient;
    private final PlayerProvisioningService provisioningService;
    private final GameJwtService jwtService;

    public SessionService(
            PlatformRedeemClient redeemClient,
            PlayerProvisioningService provisioningService,
            GameJwtService jwtService
    ) {
        this.redeemClient = redeemClient;
        this.provisioningService = provisioningService;
        this.jwtService = jwtService;
    }

    public SessionExchangeResponse exchangeTicket(String ticket) {
        PlatformRedeemClient.RedeemedTicket redeemed = redeemClient.redeem(ticket);
        return createSession(redeemed.playerId(), redeemed.displayName(), redeemed.avatarUrl());
    }

    public SessionExchangeResponse createDevSession(UUID playerId, String displayName) {
        return createSession(playerId, displayName, null);
    }

    private SessionExchangeResponse createSession(UUID playerId, String displayName, String avatarUrl) {
        PlayerProgression prog = provisioningService.ensureProvisioned(playerId, displayName);
        String token = jwtService.issueToken(prog.getPlayerId(), prog.getDisplayName());
        return new SessionExchangeResponse(
                token,
                jwtService.ttlSeconds(),
                prog.getPlayerId(),
                prog.getDisplayName(),
                avatarUrl
        );
    }

    public record SessionExchangeResponse(
            String accessToken,
            long expiresIn,
            UUID playerId,
            String displayName,
            String avatarUrl
    ) {}
}
