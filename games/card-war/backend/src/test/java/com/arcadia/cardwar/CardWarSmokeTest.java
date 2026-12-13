package com.arcadia.cardwar;

import org.junit.jupiter.api.Test;

import static org.assertj.core.api.Assertions.assertThat;

class CardWarSmokeTest {

    @Test
    void applicationClassIsPresent() {
        assertThat(CardWarApplication.class.getSimpleName()).isEqualTo("CardWarApplication");
    }
}
