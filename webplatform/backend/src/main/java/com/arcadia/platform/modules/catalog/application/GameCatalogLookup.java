package com.arcadia.platform.modules.catalog.application;

import java.util.Optional;

public interface GameCatalogLookup {
    Optional<LaunchableGameDto> findBySlug(String slug);
}
