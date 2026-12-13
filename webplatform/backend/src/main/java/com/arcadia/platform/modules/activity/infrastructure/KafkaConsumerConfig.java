package com.arcadia.platform.modules.activity.infrastructure;

import org.apache.kafka.clients.admin.NewTopic;
import org.apache.kafka.common.TopicPartition;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.TopicBuilder;
import org.springframework.kafka.core.KafkaTemplate;
import org.springframework.kafka.listener.CommonErrorHandler;
import org.springframework.kafka.listener.DeadLetterPublishingRecoverer;
import org.springframework.kafka.listener.DefaultErrorHandler;
import org.springframework.kafka.support.ExponentialBackOffWithMaxRetries;

@Configuration
public class KafkaConsumerConfig {

    @Bean
    public NewTopic gameEventsTopic(
            @Value("${arcadia.kafka.game-events-topic:arcadia.game.events.v1}") String topicName
    ) {
        return TopicBuilder.name(topicName).partitions(3).replicas(1).build();
    }

    @Bean
    public NewTopic gameEventsDlqTopic(
            @Value("${arcadia.kafka.game-events-dlq-topic:arcadia.game.events.v1.dlq}") String dlqTopicName
    ) {
        return TopicBuilder.name(dlqTopicName).partitions(3).replicas(1).build();
    }

    @Bean
    public CommonErrorHandler kafkaCommonErrorHandler(
            KafkaTemplate<String, String> kafkaTemplate,
            @Value("${arcadia.kafka.game-events-dlq-topic:arcadia.game.events.v1.dlq}") String dlqTopicName
    ) {
        DeadLetterPublishingRecoverer recoverer = new DeadLetterPublishingRecoverer(
                kafkaTemplate,
                (record, ex) -> new TopicPartition(dlqTopicName, record.partition())
        );
        ExponentialBackOffWithMaxRetries backOff = new ExponentialBackOffWithMaxRetries(3);
        backOff.setInitialInterval(250L);
        backOff.setMultiplier(2.0);
        backOff.setMaxInterval(2000L);
        return new DefaultErrorHandler(recoverer, backOff);
    }
}
