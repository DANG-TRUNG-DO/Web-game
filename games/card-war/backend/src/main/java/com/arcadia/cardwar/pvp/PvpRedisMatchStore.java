package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.config.CardWarProperties;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.RedisCallback;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

@Service
public class PvpRedisMatchStore {

    private static final Logger log = LoggerFactory.getLogger(PvpRedisMatchStore.class);
    private static final Duration ROOM_NODE_TTL = Duration.ofMinutes(30);
    private static final Duration OWNER_LEASE_TTL = Duration.ofSeconds(30);
    private static final Duration MATCH_LOG_TTL = Duration.ofHours(2);

    private final StringRedisTemplate redis;
    private final ObjectMapper objectMapper;
    private final boolean enabled;
    private final String nodeId;

    public PvpRedisMatchStore(
            ObjectProvider<StringRedisTemplate> redisProvider,
            ObjectMapper objectMapper,
            CardWarProperties properties
    ) {
        this.redis = redisProvider.getIfAvailable();
        this.objectMapper = objectMapper;
        this.enabled = properties.pvp() != null && properties.pvp().redisEnabled() && this.redis != null;
        this.nodeId = properties.pvp() != null ? properties.pvp().effectiveNodeId() : "cardwar-node-1";
    }

    public boolean isEnabled() {
        return enabled;
    }

    public String getNodeId() {
        return nodeId;
    }

    public boolean tryAcquireOwnership(UUID roomId) {
        if (!enabled || roomId == null) return true;
        String key = matchOwnerKey(roomId);
        try {
            Boolean acquired = redis.opsForValue().setIfAbsent(key, nodeId, OWNER_LEASE_TTL);
            if (Boolean.TRUE.equals(acquired)) {
                return true;
            }
            String currentOwner = redis.opsForValue().get(key);
            if (nodeId.equals(currentOwner)) {
                redis.expire(key, OWNER_LEASE_TTL);
                return true;
            }
            return false;
        } catch (Exception ex) {
            log.warn("Redis tryAcquireOwnership failed for {}: {}", roomId, ex.getMessage());
            return true; // fail-open only when Redis is unreachable
        }
    }

    public void renewOwnership(UUID roomId) {
        if (!enabled || roomId == null) return;
        String key = matchOwnerKey(roomId);
        try {
            String currentOwner = redis.opsForValue().get(key);
            if (nodeId.equals(currentOwner)) {
                redis.expire(key, OWNER_LEASE_TTL);
            }
        } catch (Exception ex) {
            log.warn("Redis renewOwnership failed for {}: {}", roomId, ex.getMessage());
        }
    }

    public void registerRoomNode(String roomCode) {
        if (!enabled) return;
        try {
            redis.opsForValue().set(roomNodeKey(roomCode), nodeId, ROOM_NODE_TTL);
        } catch (Exception ex) {
            log.warn("Redis registerRoomNode failed for {}: {}", roomCode, ex.getMessage());
        }
    }

    public Optional<String> resolveRoomNode(String roomCode) {
        if (!enabled) return Optional.empty();
        try {
            return Optional.ofNullable(redis.opsForValue().get(roomNodeKey(roomCode)));
        } catch (Exception ex) {
            return Optional.empty();
        }
    }

    public boolean saveMatchMeta(
            UUID roomId,
            long rngSeed,
            List<String> hostCardCodes,
            List<String> guestCardCodes,
            String startingTeam
    ) {
        if (!enabled || roomId == null) return true;
        try {
            Map<String, Object> meta = new LinkedHashMap<>();
            meta.put("rngSeed", rngSeed);
            meta.put("hostCardCodes", hostCardCodes);
            meta.put("guestCardCodes", guestCardCodes);
            meta.put("startingTeam", startingTeam);
            meta.put("nodeId", nodeId);
            redis.opsForValue().set(matchMetaKey(roomId), objectMapper.writeValueAsString(meta), MATCH_LOG_TTL);
            return true;
        } catch (Exception ex) {
            log.warn("Redis saveMatchMeta failed for {}: {}", roomId, ex.getMessage());
            return false;
        }
    }

    public Optional<Map<String, Object>> loadMatchMeta(UUID roomId) {
        if (!enabled || roomId == null) return Optional.empty();
        try {
            String raw = redis.opsForValue().get(matchMetaKey(roomId));
            if (raw == null || raw.isBlank()) return Optional.empty();
            return Optional.of(objectMapper.readValue(raw, new TypeReference<>() {}));
        } catch (Exception ex) {
            return Optional.empty();
        }
    }

    public boolean appendCommand(
            UUID roomId,
            String team,
            String type,
            Map<String, Object> cmd,
            long hostSeq,
            long guestSeq
    ) {
        if (!enabled || roomId == null) return true;
        Map<String, Object> entry = new LinkedHashMap<>();
        entry.put("team", team);
        entry.put("type", type);
        entry.put("cmd", cmd != null ? cmd : Map.of());
        entry.put("hostSeq", hostSeq);
        entry.put("guestSeq", guestSeq);

        for (int attempt = 1; attempt <= 2; attempt++) {
            try {
                byte[] keyBytes = matchCmdsKey(roomId).getBytes(StandardCharsets.UTF_8);
                byte[] valBytes = objectMapper.writeValueAsBytes(entry);
                long ttlSeconds = MATCH_LOG_TTL.toSeconds();
                redis.executePipelined((RedisCallback<Object>) connection -> {
                    connection.listCommands().rPush(keyBytes, valBytes);
                    connection.keyCommands().expire(keyBytes, ttlSeconds);
                    return null;
                });
                return true;
            } catch (Exception ex) {
                log.warn("Redis appendCommand attempt {} failed for {}: {}", attempt, roomId, ex.getMessage());
            }
        }
        return false;
    }

    public List<Map<String, Object>> loadCommands(UUID roomId) {
        if (!enabled || roomId == null) return List.of();
        try {
            List<String> rawList = redis.opsForList().range(matchCmdsKey(roomId), 0, -1);
            if (rawList == null) return List.of();
            List<Map<String, Object>> out = new ArrayList<>(rawList.size());
            for (String raw : rawList) {
                out.add(objectMapper.readValue(raw, new TypeReference<>() {}));
            }
            return out;
        } catch (Exception ex) {
            return List.of();
        }
    }

    public void cleanupMatch(UUID roomId, String roomCode) {
        if (!enabled) return;
        try {
            List<String> keys = new ArrayList<>(4);
            if (roomCode != null && !roomCode.isBlank()) {
                keys.add(roomNodeKey(roomCode));
            }
            if (roomId != null) {
                keys.add(matchMetaKey(roomId));
                keys.add(matchCmdsKey(roomId));
                keys.add(matchOwnerKey(roomId));
            }
            if (!keys.isEmpty()) {
                redis.delete(keys);
            }
        } catch (Exception ex) {
            log.warn("Redis cleanupMatch failed for {}/{}: {}", roomId, roomCode, ex.getMessage());
        }
    }

    private static String roomNodeKey(String roomCode) { return "pvp:room:" + roomCode + ":node"; }
    private static String matchOwnerKey(UUID roomId) { return "pvp:match:" + roomId + ":owner"; }
    private static String matchMetaKey(UUID roomId) { return "pvp:match:" + roomId + ":meta"; }
    private static String matchCmdsKey(UUID roomId) { return "pvp:match:" + roomId + ":cmds"; }
}
