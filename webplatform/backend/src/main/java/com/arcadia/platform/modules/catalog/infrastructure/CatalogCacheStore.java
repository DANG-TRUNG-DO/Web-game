package com.arcadia.platform.modules.catalog.infrastructure;

import com.arcadia.platform.modules.catalog.application.GameListResponse;
import com.arcadia.platform.modules.catalog.application.GameResponse;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.micrometer.core.instrument.MeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.util.Optional;

@Component
public class CatalogCacheStore {

    private static final Logger log = LoggerFactory.getLogger(CatalogCacheStore.class);
    private static final String LIST_VERSION_KEY = "arcadia:catalog:list-ver";
    private static final String LIST_KEY_PREFIX = "arcadia:catalog:list:v";
    private static final String SLUG_KEY_PREFIX = "arcadia:catalog:slug:";
    private static final String METRIC_NAME = "arcadia.cache.catalog.requests";

    private final StringRedisTemplate redisTemplate;
    private final ObjectMapper objectMapper;
    private final MeterRegistry meterRegistry;
    private final Duration ttl;
    private final boolean enabled;

    public CatalogCacheStore(
            StringRedisTemplate redisTemplate,
            ObjectMapper objectMapper,
            MeterRegistry meterRegistry,
            @Value("${arcadia.cache.catalog-ttl-seconds:300}") long ttlSeconds,
            @Value("${arcadia.cache.enabled:true}") boolean enabled
    ) {
        this.redisTemplate = redisTemplate;
        this.objectMapper = objectMapper;
        this.meterRegistry = meterRegistry;
        this.ttl = Duration.ofSeconds(Math.max(1L, ttlSeconds));
        this.enabled = enabled;
    }

    public Optional<GameListResponse> getList(String genre, String q, String cursor, int limit) {
        if (!enabled) {
            return Optional.empty();
        }
        try {
            String key = buildListKey(genre, q, cursor, limit);
            String cachedJson = redisTemplate.opsForValue().get(key);
            if (cachedJson == null) {
                recordMetric("list", "miss");
                return Optional.empty();
            }
            GameListResponse parsed = objectMapper.readValue(cachedJson, GameListResponse.class);
            recordMetric("list", "hit");
            return Optional.of(parsed);
        } catch (Exception ex) {
            log.warn("Redis unavailable when reading catalog list cache; falling back to DB: {}", ex.getMessage());
            recordMetric("list", "fallback");
            return Optional.empty();
        }
    }

    public void putList(String genre, String q, String cursor, int limit, GameListResponse response) {
        if (!enabled) {
            return;
        }
        try {
            String key = buildListKey(genre, q, cursor, limit);
            String json = objectMapper.writeValueAsString(response);
            redisTemplate.opsForValue().set(key, json, ttl);
        } catch (Exception ex) {
            log.warn("Redis unavailable when writing catalog list cache: {}", ex.getMessage());
        }
    }

    public Optional<GameResponse> getBySlug(String slug) {
        if (!enabled) {
            return Optional.empty();
        }
        try {
            String cachedJson = redisTemplate.opsForValue().get(SLUG_KEY_PREFIX + slug);
            if (cachedJson == null) {
                recordMetric("slug", "miss");
                return Optional.empty();
            }
            GameResponse parsed = objectMapper.readValue(cachedJson, GameResponse.class);
            recordMetric("slug", "hit");
            return Optional.of(parsed);
        } catch (Exception ex) {
            log.warn("Redis unavailable when reading catalog slug cache ({}); falling back to DB: {}", slug, ex.getMessage());
            recordMetric("slug", "fallback");
            return Optional.empty();
        }
    }

    public void putBySlug(String slug, GameResponse response) {
        if (!enabled) {
            return;
        }
        try {
            String json = objectMapper.writeValueAsString(response);
            redisTemplate.opsForValue().set(SLUG_KEY_PREFIX + slug, json, ttl);
        } catch (Exception ex) {
            log.warn("Redis unavailable when writing catalog slug cache ({}): {}", slug, ex.getMessage());
        }
    }

    public void evictForSlugAndInvalidateLists(String slug) {
        try {
            redisTemplate.delete(SLUG_KEY_PREFIX + slug);
            redisTemplate.opsForValue().increment(LIST_VERSION_KEY);
        } catch (Exception ex) {
            log.warn("Redis unavailable when evicting catalog cache for {}: {}", slug, ex.getMessage());
        }
    }

    private String buildListKey(String genre, String q, String cursor, int limit) {
        String ver = redisTemplate.opsForValue().get(LIST_VERSION_KEY);
        if (ver == null) {
            ver = "0";
        }
        return LIST_KEY_PREFIX + ver
                + ":g=" + (genre == null ? "_" : genre)
                + ":q=" + (q == null ? "_" : q)
                + ":c=" + (cursor == null ? "_" : cursor)
                + ":l=" + limit;
    }

    private void recordMetric(String operation, String result) {
        meterRegistry.counter(METRIC_NAME, "operation", operation, "result", result).increment();
    }
}
