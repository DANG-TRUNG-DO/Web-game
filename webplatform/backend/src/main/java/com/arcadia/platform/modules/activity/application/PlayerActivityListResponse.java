package com.arcadia.platform.modules.activity.application;

import java.util.List;

public record PlayerActivityListResponse(
        List<PlayerActivityItemResponse> items
) {
}
