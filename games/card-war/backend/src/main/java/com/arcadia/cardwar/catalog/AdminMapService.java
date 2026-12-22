package com.arcadia.cardwar.catalog;

import com.arcadia.cardwar.shared.ApiException;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.Map;

@Service
public class AdminMapService {

    private final BattlefieldMapRepository mapRepo;

    public AdminMapService(BattlefieldMapRepository mapRepo) {
        this.mapRepo = mapRepo;
    }

    @Transactional
    public CatalogController.BattlefieldMapDto createMap(UpsertMapRequest request) {
        String code = request.code().trim();
        if (mapRepo.findByCode(code).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "Map Already Exists", "Map code already exists: " + code);
        }

        if (request.isDefault()) {
            clearOtherDefaults(code);
        }

        BattlefieldMapDefinition entity = new BattlefieldMapDefinition();
        entity.setCode(code);
        entity.setName(request.name().trim());
        entity.setLayoutJson(new LinkedHashMap<>(request.layout()));
        entity.setDefaultMap(request.isDefault());
        Instant now = Instant.now();
        entity.setCreatedAt(now);
        entity.setUpdatedAt(now);
        return CatalogController.BattlefieldMapDto.from(mapRepo.save(entity));
    }

    @Transactional
    public CatalogController.BattlefieldMapDto updateMap(String pathCode, UpsertMapRequest request) {
        String code = pathCode.trim();
        BattlefieldMapDefinition entity = mapRepo.findByCode(code)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Map Not Found", "Map does not exist: " + code));

        if (request.isDefault()) {
            clearOtherDefaults(code);
        }

        entity.setName(request.name().trim());
        entity.setLayoutJson(new LinkedHashMap<>(request.layout()));
        entity.setDefaultMap(request.isDefault());
        entity.setUpdatedAt(Instant.now());
        return CatalogController.BattlefieldMapDto.from(mapRepo.save(entity));
    }

    @Transactional
    public void deleteMap(String pathCode) {
        String code = pathCode.trim();
        BattlefieldMapDefinition entity = mapRepo.findByCode(code)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Map Not Found", "Map does not exist: " + code));
        mapRepo.delete(entity);
    }

    private void clearOtherDefaults(String keepCode) {
        for (BattlefieldMapDefinition existing : mapRepo.findAllByOrderByIdAsc()) {
            if (existing.isDefaultMap() && !existing.getCode().equals(keepCode)) {
                existing.setDefaultMap(false);
                mapRepo.save(existing);
            }
        }
    }

    public record UpsertMapRequest(
            @NotBlank @Size(max = 64) String code,
            @NotBlank @Size(max = 100) String name,
            @NotNull Map<String, Object> layout,
            boolean isDefault
    ) {}
}
