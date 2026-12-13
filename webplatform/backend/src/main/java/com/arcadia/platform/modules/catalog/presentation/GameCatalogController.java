package com.arcadia.platform.modules.catalog.presentation;

import com.arcadia.platform.modules.catalog.application.GameCatalogService;
import com.arcadia.platform.modules.catalog.application.GameListResponse;
import com.arcadia.platform.modules.catalog.application.GameResponse;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/games")
public class GameCatalogController {

    private final GameCatalogService gameCatalogService;

    public GameCatalogController(GameCatalogService gameCatalogService) {
        this.gameCatalogService = gameCatalogService;
    }

    @GetMapping
    public GameListResponse listGames(
            @RequestParam(required = false) String genre,
            @RequestParam(required = false) String q,
            @RequestParam(required = false) String cursor,
            @RequestParam(required = false) Integer limit
    ) {
        return gameCatalogService.listPublishedGames(genre, q, cursor, limit);
    }

    @GetMapping("/{slug}")
    public GameResponse getGameBySlug(@PathVariable String slug) {
        return gameCatalogService.getGameBySlug(slug);
    }
}
