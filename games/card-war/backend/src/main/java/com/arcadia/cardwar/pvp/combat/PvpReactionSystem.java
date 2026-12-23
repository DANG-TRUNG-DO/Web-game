package com.arcadia.cardwar.pvp.combat;

import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.List;
import java.util.Locale;

/**
 * Data-driven Status Reaction Rules + bounded FIFO ActionQueue (MAX_REACTION_DEPTH = 4).
 * Mirrors games/card-war/client/scripts/core/reaction_system.gd.
 */
public final class PvpReactionSystem {

    public static final int MAX_REACTION_DEPTH = 4;

    public record ReactionRule(
            String id,
            String labelVi,
            String existingStatus,
            String incomingStatus,
            int bonusDamage,
            boolean consumeExisting,
            boolean consumeIncoming,
            int splashDamage,
            String applyStatus,
            int applyTurns,
            int applyValue
    ) {
        public ReactionRule(
                String id,
                String labelVi,
                String existingStatus,
                String incomingStatus,
                int bonusDamage,
                boolean consumeExisting,
                String applyStatus,
                int applyTurns,
                int applyValue
        ) {
            this(id, labelVi, existingStatus, incomingStatus, bonusDamage, consumeExisting, false, 0, applyStatus, applyTurns, applyValue);
        }
    }

    public record QueuedReaction(
            ReactionRule rule,
            int depth
    ) {}

    public static final List<ReactionRule> RULES = List.of(
            new ReactionRule(
                    "VENOM_EXPLOSION",
                    "Nổ Độc",
                    PvpStatusRegistry.POISON,
                    PvpStatusRegistry.BURN,
                    8,
                    true,
                    "",
                    0,
                    0
            ),
            new ReactionRule(
                    "THERMAL_SHOCK",
                    "Sốc Nhiệt",
                    PvpStatusRegistry.BURN,
                    PvpStatusRegistry.STUN,
                    6,
                    false,
                    PvpStatusRegistry.VULNERABLE,
                    1,
                    25
            ),
            new ReactionRule(
                    "TOXIC_SHATTER",
                    "Độc Toái",
                    PvpStatusRegistry.POISON,
                    PvpStatusRegistry.VULNERABLE,
                    4,
                    false,
                    "",
                    0,
                    0
            ),
            new ReactionRule(
                    "VAPORIZE",
                    "Bốc Hơi",
                    PvpStatusRegistry.WET,
                    PvpStatusRegistry.BURN,
                    6,
                    true,
                    true,
                    0,
                    "",
                    0,
                    0
            ),
            new ReactionRule(
                    "VAPORIZE",
                    "Bốc Hơi",
                    PvpStatusRegistry.BURN,
                    PvpStatusRegistry.WET,
                    6,
                    true,
                    true,
                    0,
                    "",
                    0,
                    0
            ),
            new ReactionRule(
                    "FREEZE",
                    "Đóng Băng",
                    PvpStatusRegistry.WET,
                    PvpStatusRegistry.CHILL,
                    3,
                    true,
                    false,
                    0,
                    PvpStatusRegistry.STUN,
                    1,
                    0
            ),
            new ReactionRule(
                    "FREEZE",
                    "Đóng Băng",
                    PvpStatusRegistry.CHILL,
                    PvpStatusRegistry.WET,
                    3,
                    false,
                    true,
                    0,
                    PvpStatusRegistry.STUN,
                    1,
                    0
            ),
            new ReactionRule(
                    "ELECTRO_CHARGE",
                    "Điện Giật",
                    PvpStatusRegistry.WET,
                    PvpStatusRegistry.SHOCK,
                    6,
                    false,
                    false,
                    3,
                    PvpStatusRegistry.SKILL_LOCK,
                    1,
                    0
            ),
            new ReactionRule(
                    "ELECTRO_CHARGE",
                    "Điện Giật",
                    PvpStatusRegistry.SHOCK,
                    PvpStatusRegistry.WET,
                    6,
                    false,
                    false,
                    3,
                    PvpStatusRegistry.SKILL_LOCK,
                    1,
                    0
            ),
            new ReactionRule(
                    "MELT",
                    "Tan Chảy",
                    PvpStatusRegistry.CHILL,
                    PvpStatusRegistry.BURN,
                    6,
                    true,
                    true,
                    0,
                    PvpStatusRegistry.WET,
                    2,
                    0
            ),
            new ReactionRule(
                    "MELT",
                    "Tan Chảy",
                    PvpStatusRegistry.BURN,
                    PvpStatusRegistry.CHILL,
                    6,
                    true,
                    true,
                    0,
                    PvpStatusRegistry.WET,
                    2,
                    0
            )
    );

    private PvpReactionSystem() {}

    public static List<ReactionRule> findTriggeredRules(PvpCreatureInstance target, String incomingStatus) {
        if (target == null || !target.isAlive() || incomingStatus == null || incomingStatus.isBlank()) {
            return List.of();
        }
        String normIn = incomingStatus.trim().toUpperCase(Locale.ROOT);
        List<ReactionRule> out = new ArrayList<>();
        for (ReactionRule rule : RULES) {
            if (rule.incomingStatus().equals(normIn) && target.hasStatus(rule.existingStatus())) {
                out.add(rule);
            }
        }
        return out;
    }

    public static Deque<QueuedReaction> createInitialQueue(PvpCreatureInstance target, String incomingStatus) {
        Deque<QueuedReaction> queue = new ArrayDeque<>();
        for (ReactionRule r : findTriggeredRules(target, incomingStatus)) {
            queue.addLast(new QueuedReaction(r, 1));
        }
        return queue;
    }
}
