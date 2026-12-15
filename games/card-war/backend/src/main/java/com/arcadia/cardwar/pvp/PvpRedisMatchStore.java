package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.config.CardWarProperties;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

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

    public void registerRoomNode(String roomCode) {
        if (!enabled) return;
        try {
            redis.opsForValue().set(roomNodeKey(roomCode), nodeId, ROOM_NODE_TTL);
        } catch (Exception ex) {
            log.warn("Redis registerRoomNode failed for {}: {}", roomCode, ex.getMessage());
        }
    }

    public void unregisterRoomNode(String roomCode) {
        if (!enabled) return;
        try {
            redis.delete(roomNodeKey(roomCode));
        } catch (Exception ex) {
            log.warn("Redis unregisterRoomNode failed for {}: {}", roomCode, ex.getMessage());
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

    public void saveMatchMeta(
            String roomCode,
            long rngSeed,
            UUID hostDeckId,
            UUID guestDeckId,
            String startingTeam
    ) {
        if (!enabled) return;
        try {
            Map<String, Object> meta = new LinkedHashMap<>();
            meta.put("rngSeed", rngSeed);
            meta.put("hostDeckId", hostDeckId != null ? hostDeckId.toString() : "");
            meta.put("guestDeckId", guestDeckId != null ? guestDeckId.toString() : "");
            meta.put("startingTeam", startingTeam);
            meta.put("nodeId", nodeId);
            String key = matchMetaKey(roomCode);
            redis.opsForValue().set(key, objectMapper.writeValueAsString(meta), MATCH_LOG_TTL);
        } catch (Exception ex) {
            log.warn("Redis saveMatchMeta failed for {}: {}", roomCode, ex.getMessage());
        }
    }

    public Optional<Map<String, Object>> loadMatchMeta(String roomCode) {
        if (!enabled) return Optional.empty();
        try {
            String raw = redis.opsForValue().get(matchMetaKey(roomCode));
            if (raw == null || raw.isBlank()) return Optional.empty();
            return Optional.of(objectMapper.readValue(raw, new TypeReference<>() {}));
        } catch (Exception ex) {
            return Optional.empty();
        }
    }

    public void appendCommand(String roomCode, String team, String type, Map<String, Object> cmd) {
        if (!enabled) return;
        try {
            Map<String, Object> entry = new LinkedHashMap<>();
            entry.put("team", team);
            entry.put("type", type);
            entry.put("cmd", cmd);
            String key = matchCmdsKey(roomCode);
            redis.opsForList().rightPush(key, objectMapper.writeValueAsString(entry));
            redis.expire(key, MATCH_LOG_TTL);
        } catch (Exception ex) {
            log.warn("Redis appendCommand failed for {}: {}", roomCode, ex.getMessage());
        }
    }

    public List<Map<String, Object>> loadCommands(String roomCode) {
        if (!enabled) return List.of();
        try {
            List<String> rawList = redis.opsForList().range(matchCmdsKey(roomCode), 0, -1);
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

    public void appendEvents(String roomCode, long seq, String action, List<Map<String, Object>> events) {
        if (!enabled || events == null || events.isEmpty()) return;
        try {
            Map<String, Object> entry = Map.of("seq", seq, "action", action, "events", events);
            String key = matchEventsKey(roomCode);
            redis.opsForList().rightPush(key, objectMapper.writeValueAsString(entry));
            redis.expire(key, MATCH_LOG_TTL);
        } catch (Exception ex) {
            log.warn("Redis appendEvents failed for {}: {}", roomCode, ex.getMessage());
        }
    }

    private static String roomNodeKey(String roomCode) { return "pvp:room:" + roomCode + ":node"; }
    private static String matchMetaKey(String roomCode) { return "pvp:match:" + roomCode + ":meta"; }
    private static String matchCmdsKey(String roomCode) { return "pvp:match:" + roomCode + ":cmds"; }
    private static String matchEventsKey(String roomCode) { return "pvp:match:" + roomCode + ":events"; }
}
