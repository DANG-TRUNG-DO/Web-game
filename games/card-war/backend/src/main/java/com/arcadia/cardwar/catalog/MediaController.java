package com.arcadia.cardwar.catalog;

import com.arcadia.cardwar.shared.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.time.Duration;
import java.util.Base64;
import java.util.Set;
import java.util.UUID;

@RestController
public class MediaController {

    private static final int MAX_BYTES = 2 * 1024 * 1024; // 2 MB
    private static final Set<String> ALLOWED_TYPES = Set.of(
            "image/png", "image/jpeg", "image/webp"
    );

    private final CardMediaRepository mediaRepo;

    public MediaController(CardMediaRepository mediaRepo) {
        this.mediaRepo = mediaRepo;
    }

    @PostMapping("/api/v1/admin/media")
    @PreAuthorize("hasRole('ADMIN')")
    @ResponseStatus(HttpStatus.CREATED)
    public UploadMediaResponse uploadMedia(@Valid @RequestBody UploadMediaRequest request) {
        String ct = normalizeContentType(request.contentType(), request.fileName());
        if (!ALLOWED_TYPES.contains(ct)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Unsupported Media Type",
                    "Only PNG, JPEG, and WebP images are allowed");
        }
        byte[] bytes;
        try {
            bytes = Base64.getDecoder().decode(request.base64Data().trim());
        } catch (IllegalArgumentException ex) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Base64", "Invalid base64Data payload");
        }
        if (bytes.length == 0 || bytes.length > MAX_BYTES) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Image Size",
                    "Image must be between 1 byte and 2 MB");
        }

        String id = "m_" + UUID.randomUUID().toString().replace("-", "").substring(0, 16);
        mediaRepo.save(new CardMedia(id, ct, bytes));
        return new UploadMediaResponse(id, "/api/v1/media/" + id);
    }

    @GetMapping("/api/v1/media/{id}")
    public ResponseEntity<byte[]> getMedia(@PathVariable String id) {
        CardMedia media = mediaRepo.findById(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Media Not Found", "Media not found: " + id));
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(media.getContentType()))
                .cacheControl(CacheControl.maxAge(Duration.ofDays(365)).cachePublic().immutable())
                .body(media.getData());
    }

    private static String normalizeContentType(String contentType, String fileName) {
        if (contentType != null && !contentType.isBlank()) {
            String lower = contentType.trim().toLowerCase();
            if ("image/jpg".equals(lower)) {
                return "image/jpeg";
            }
            return lower;
        }
        String fn = fileName == null ? "" : fileName.trim().toLowerCase();
        if (fn.endsWith(".jpg") || fn.endsWith(".jpeg")) {
            return "image/jpeg";
        }
        if (fn.endsWith(".webp")) {
            return "image/webp";
        }
        return "image/png";
    }

    public record UploadMediaRequest(
            String fileName,
            String contentType,
            @NotBlank String base64Data
    ) {}

    public record UploadMediaResponse(
            String id,
            String url
    ) {}
}
