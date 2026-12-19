package com.arcadia.cardwar.catalog;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/maps")
@PreAuthorize("hasRole('ADMIN')")
public class AdminMapController {

    private final AdminMapService adminMapService;

    public AdminMapController(AdminMapService adminMapService) {
        this.adminMapService = adminMapService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public CatalogController.BattlefieldMapDto createMap(
            @Valid @RequestBody AdminMapService.UpsertMapRequest request
    ) {
        return adminMapService.createMap(request);
    }

    @PutMapping("/{code}")
    public CatalogController.BattlefieldMapDto updateMap(
            @PathVariable String code,
            @Valid @RequestBody AdminMapService.UpsertMapRequest request
    ) {
        return adminMapService.updateMap(code, request);
    }

    @DeleteMapping("/{code}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void deleteMap(@PathVariable String code) {
        adminMapService.deleteMap(code);
    }
}
