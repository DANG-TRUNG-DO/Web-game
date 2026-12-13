package com.arcadia.platform.modules.gamelaunch.infrastructure;

import com.arcadia.platform.shared.kernel.ApiException;
import io.micrometer.core.instrument.MeterRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

@Component
public class LaunchRateLimiter {

    private static final Logger log = LoggerFactory.getLogger(LaunchRateLimiter.class);
    private static final String KEY_PREFIX = "arcadia:ratelimit:launch:";
    private static final DefaultRedisScript<Long> INCR_WITH_TTL_SCRIPT = new DefaultRedisScript<>(
            """
            local current = redis.call('INCR', KEYS[1])
            if current == 1 then
                redis.call('EXPIRE', KEYS[1], tonumber(ARGV[1]))
            end
            return current
            """,
            Long.class
    );

    private final StringRedisTemplate redisTemplate;
    private final MeterRegistry meterRegistry;
    private final int maxRequestsPerMinute;

    public LaunchRateLimiter(
            StringRedisTemplate redisTemplate,
            MeterRegistry meterRegistry,
            @Value("${arcadia.launch.rate-limit-per-minute:10}") int maxRequestsPerMinute
    ) {
        this.redisTemplate = redisTemplate;
        this.meterRegistry = meterRegistry;
        this.maxRequestsPerMinute = maxRequestsPerMinute;
    }

    public void enforceLimit(UUID userSubject, Instant now) {
        if (maxRequestsPerMinute <= 0) {
            return;
        }
        long epochMinute = now.getEpochSecond() / 60L;
        String key = KEY_PREFIX + userSubject + ":" + epochMinute;

        final Long count;
        try {
            count = redisTemplate.execute(INCR_WITH_TTL_SCRIPT, List.of(key), "65");
        } catch (RuntimeException ex) {
            log.warn("Redis unavailable during launch rate-limit check; failing open: {}", ex.getMessage());
            meterRegistry.counter("arcadia.launch.ratelimit.checks", "result", "fallback").increment();
            return;
        }

        if (count != null && count > maxRequestsPerMinute) {
            meterRegistry.counter("arcadia.launch.ratelimit.checks", "result", "throttled").increment();
            throw ApiException.tooManyRequests(
                    "Launch rate limit exceeded (" + maxRequestsPerMinute + " requests per minute). Please wait a moment."
            );
        }
        meterRegistry.counter("arcadia.launch.ratelimit.checks", "result", "allowed").increment();
    }
}
