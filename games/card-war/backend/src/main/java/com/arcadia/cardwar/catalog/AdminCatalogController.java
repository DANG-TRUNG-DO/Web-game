package com.arcadia.cardwar.catalog;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/cards")
@PreAuthorize("hasRole('ADMIN')")
public class AdminCatalogController {

    private final AdminCatalogService adminCatalogService;

    public AdminCatalogController(AdminCatalogService adminCatalogService) {
        this.adminCatalogService = adminCatalogService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public AdminCatalogService.AdminCardEntryResponse createCard(
            @Valid @RequestBody AdminCatalogService.UpsertCardRequest request
    ) {
        return adminCatalogService.createCard(request);
    }

    @PutMapping("/{code}")
    public AdminCatalogService.AdminCardEntryResponse updateCard(
            @PathVariable String code,
            @Valid @RequestBody AdminCatalogService.UpsertCardRequest request
    ) {
        return adminCatalogService.updateCard(code, request);
    }
}
