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
            String applyStatus,
            int applyTurns,
            int applyValue
    ) {}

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
