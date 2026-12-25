package com.arcadia.cardwar.session;

import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProvisioningService;
import com.arcadia.cardwar.security.GameJwtService;
import com.arcadia.cardwar.security.GamePrincipal;
import org.springframework.stereotype.Service;

import java.util.List;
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
        return createSession(redeemed.playerId(), redeemed.displayName(), redeemed.avatarUrl(), redeemed.roles());
    }

    public SessionExchangeResponse createDevSession(UUID playerId, String displayName, List<String> roles) {
        return createSession(playerId, displayName, null, roles);
    }

    public SessionExchangeResponse refreshSession(GamePrincipal principal) {
        return createSession(principal.playerId(), principal.displayName(), null, principal.roles());
    }

    private SessionExchangeResponse createSession(UUID playerId, String displayName, String avatarUrl, List<String> rawRoles) {
        List<String> roles = normalizeRoles(rawRoles);
        PlayerProgression prog = provisioningService.ensureProvisioned(playerId, displayName);
        String token = jwtService.issueToken(prog.getPlayerId(), prog.getDisplayName(), roles);
        return new SessionExchangeResponse(
                token,
                jwtService.ttlSeconds(),
                prog.getPlayerId(),
                prog.getDisplayName(),
                avatarUrl,
                roles
        );
    }

    private List<String> normalizeRoles(List<String> rawRoles) {
        if (rawRoles == null || rawRoles.isEmpty()) {
            return List.of("PLAYER");
        }
        List<String> normalized = rawRoles.stream()
                .filter(r -> r != null && !r.isBlank())
                .map(r -> r.trim().toUpperCase())
                .distinct()
                .toList();
        return normalized.isEmpty() ? List.of("PLAYER") : normalized;
    }

    public record SessionExchangeResponse(
            String accessToken,
            long expiresIn,
            UUID playerId,
            String displayName,
            String avatarUrl,
            List<String> roles
    ) {}
}
