package com.arcadia.platform.modules.catalog.presentation;

import com.arcadia.platform.modules.catalog.application.GameCatalogService;
import com.arcadia.platform.modules.catalog.application.GameResponse;
import com.arcadia.platform.modules.catalog.application.RotateApiKeyResponse;
import com.arcadia.platform.modules.catalog.application.UpdateGameStatusRequest;
import com.arcadia.platform.modules.catalog.application.UpsertGameRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/v1/admin/games")
@PreAuthorize("hasRole('ADMIN')")
public class AdminGameController {

    private final GameCatalogService gameCatalogService;

    public AdminGameController(GameCatalogService gameCatalogService) {
        this.gameCatalogService = gameCatalogService;
    }

    @GetMapping
    public List<GameResponse> listAllGames() {
        return gameCatalogService.listAllGamesForAdmin();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public GameResponse createGame(@Valid @RequestBody UpsertGameRequest request) {
        return gameCatalogService.createGame(request);
    }

    @PutMapping("/{slug}")
    public GameResponse updateGame(
            @PathVariable String slug,
            @Valid @RequestBody UpsertGameRequest request
    ) {
        return gameCatalogService.updateGame(slug, request);
    }

    @PatchMapping("/{slug}/status")
    public GameResponse updateGameStatus(
            @PathVariable String slug,
            @Valid @RequestBody UpdateGameStatusRequest request
    ) {
        return gameCatalogService.updateGameStatus(slug, request.status());
    }

    @PostMapping("/{slug}/api-key/rotate")
    public RotateApiKeyResponse rotateApiKey(@PathVariable String slug) {
        return gameCatalogService.rotateApiKey(slug);
    }
}
