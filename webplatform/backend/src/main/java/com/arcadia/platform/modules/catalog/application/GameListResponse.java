package com.arcadia.platform.modules.catalog.application;

import java.util.List;

public record GameListResponse(
        List<GameResponse> items,
        String nextCursor,
        boolean hasMore
) {
}
