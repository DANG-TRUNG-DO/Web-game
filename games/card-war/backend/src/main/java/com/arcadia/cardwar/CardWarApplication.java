package com.arcadia.cardwar;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.scheduling.annotation.EnableScheduling;

@SpringBootApplication
@EnableScheduling
public class CardWarApplication {

    public static void main(String[] args) {
        SpringApplication.run(CardWarApplication.class, args);
    }
}
