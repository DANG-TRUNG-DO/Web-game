package com.arcadia.platform.modules.activity.infrastructure;

import com.arcadia.platform.modules.activity.application.ActivityService;
import com.arcadia.platform.modules.activity.application.GameMatchCompletedEvent;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;

@Component
public class GameEventKafkaConsumer {

    private static final Logger log = LoggerFactory.getLogger(GameEventKafkaConsumer.class);

    private final ActivityService activityService;
    private final ObjectMapper objectMapper;

    public GameEventKafkaConsumer(ActivityService activityService, ObjectMapper objectMapper) {
        this.activityService = activityService;
        this.objectMapper = objectMapper;
    }

    @KafkaListener(
            topics = "${arcadia.kafka.game-events-topic:arcadia.game.events.v1}",
            groupId = "${spring.kafka.consumer.group-id:arcadia-platform-consumer}"
    )
    public void onMessage(String rawJson) throws JsonProcessingException {
        GameMatchCompletedEvent event = objectMapper.readValue(rawJson, GameMatchCompletedEvent.class);
        boolean applied = activityService.processMatchCompletedEvent(event);
        log.debug("Handled Kafka game event id={} applied={}", event.eventId(), applied);
    }
}
