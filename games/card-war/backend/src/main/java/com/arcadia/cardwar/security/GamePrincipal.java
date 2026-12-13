package com.arcadia.cardwar.security;

import java.util.UUID;

public record GamePrincipal(
        UUID playerId,
        String displayName
) {}
