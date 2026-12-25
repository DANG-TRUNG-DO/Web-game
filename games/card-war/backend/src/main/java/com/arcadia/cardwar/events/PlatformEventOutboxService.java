package com.arcadia.cardwar.events;

import com.arcadia.cardwar.config.CardWarProperties;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

@Service
public class PlatformEventOutboxService {

    private static final Logger log = LoggerFactory.getLogger(PlatformEventOutboxService.class);
    private static final String GAME_SLUG = "card-war";
    private static final String EVENT_TYPE_MATCH_COMPLETED = "game.match.completed";
    private static final int MAX_RETRIES = 12;

    private final PlatformEventOutboxRepository outboxRepo;
    private final ObjectProvider<KafkaTemplate<String, String>> kafkaTemplateProvider;
    private final CardWarProperties properties;
    private final ObjectMapper objectMapper;
    private final TransactionTemplate requiresNewTx;

    public PlatformEventOutboxService(
            PlatformEventOutboxRepository outboxRepo,
            ObjectProvider<KafkaTemplate<String, String>> kafkaTemplateProvider,
            CardWarProperties properties,
            ObjectMapper objectMapper,
            PlatformTransactionManager txManager
    ) {
        this.outboxRepo = outboxRepo;
        this.kafkaTemplateProvider = kafkaTemplateProvider;
        this.properties = properties;
        this.objectMapper = objectMapper;
        this.requiresNewTx = new TransactionTemplate(txManager);
        this.requiresNewTx.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    /**
     * Enqueues a game.match.completed event in the caller's active database transaction
     * (Transactional Outbox pattern).
     */
    public void enqueueMatchCompleted(
            UUID matchId,
            UUID playerId,
            String mode,
            String result,
            int score,
            int expGained,
            int durationSeconds,
            Instant occurredAt
    ) {
        UUID eventId = UUID.randomUUID();
        Map<String, Object> innerPayload = new LinkedHashMap<>();
        innerPayload.put("matchId", matchId.toString());
        innerPayload.put("playerId", playerId.toString());
        innerPayload.put("mode", mode);
        innerPayload.put("result", result);
        innerPayload.put("score", Math.max(0, score));
        innerPayload.put("expGained", Math.max(0, expGained));
        innerPayload.put("durationSeconds", Math.max(1, durationSeconds));

        Map<String, Object> envelope = new LinkedHashMap<>();
        envelope.put("eventId", eventId.toString());
        envelope.put("eventType", EVENT_TYPE_MATCH_COMPLETED);
        envelope.put("schemaVersion", "1.0");
        envelope.put("occurredAt", (occurredAt != null ? occurredAt : Instant.now()).toString());
        envelope.put("gameSlug", GAME_SLUG);
        envelope.put("payload", innerPayload);

        outboxRepo.save(new PlatformEventOutbox(eventId, EVENT_TYPE_MATCH_COMPLETED, envelope));
    }

    /**
     * Publishes pending outbox events to Kafka, processing each record in its own
     * isolated transaction so a single failure never rolls back other records.
     */
    @Scheduled(fixedDelayString = "${cardwar.kafka.outbox-poll-ms:5000}")
    public void publishPendingEvents() {
        if (properties.kafka() == null || !properties.kafka().enabled()) {
            return;
        }
        KafkaTemplate<String, String> kafkaTemplate = kafkaTemplateProvider.getIfAvailable();
        if (kafkaTemplate == null) {
            return;
        }
        String topic = properties.kafka().effectiveGameEventsTopic();
        List<UUID> dueIds = outboxRepo.findDuePendingIds(Instant.now());
        for (UUID id : dueIds) {
            processSingleOutboxEntry(id, kafkaTemplate, topic);
        }
    }

    private void processSingleOutboxEntry(UUID outboxId, KafkaTemplate<String, String> kafkaTemplate, String topic) {
        requiresNewTx.executeWithoutResult(status -> {
            PlatformEventOutbox entry = outboxRepo.findPendingByIdForUpdate(outboxId).orElse(null);
            if (entry == null) {
                return;
            }
            try {
                String json = objectMapper.writeValueAsString(entry.getPayloadJson());
                String key = extractPartitionKey(entry.getPayloadJson(), entry.getEventId().toString());
                kafkaTemplate.send(topic, key, json).get(5, TimeUnit.SECONDS);
                entry.setStatus(PlatformEventOutbox.STATUS_PUBLISHED);
                entry.setLastError(null);
                entry.setUpdatedAt(Instant.now());
                outboxRepo.save(entry);
            } catch (Exception ex) {
                int retries = entry.getRetryCount() + 1;
                entry.setRetryCount(retries);
                entry.setLastError(ex.getMessage());
                entry.setUpdatedAt(Instant.now());
                if (retries >= MAX_RETRIES) {
                    entry.setStatus(PlatformEventOutbox.STATUS_FAILED);
                    log.error("Platform outbox event {} exceeded max retries ({}): {}",
                            entry.getEventId(), MAX_RETRIES, ex.getMessage());
                } else {
                    long backoffSec = Math.min(300L, 5L * (1L << Math.min(retries, 6)));
                    entry.setNextRetryAt(Instant.now().plusSeconds(backoffSec));
                    log.warn("Failed to publish platform outbox event {} (retry {}): {}",
                            entry.getEventId(), retries, ex.getMessage());
                }
                outboxRepo.save(entry);
            }
        });
    }

    @SuppressWarnings("unchecked")
    private String extractPartitionKey(Map<String, Object> envelope, String fallback) {
        Object payload = envelope.get("payload");
        if (payload instanceof Map<?, ?> map && map.get("playerId") != null) {
            return String.valueOf(map.get("playerId"));
        }
        return fallback;
    }
}
