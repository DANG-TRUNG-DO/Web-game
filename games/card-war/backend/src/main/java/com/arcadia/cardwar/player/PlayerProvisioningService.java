package com.arcadia.cardwar.player;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@Service
public class PlayerProvisioningService {

    public static final List<String> STARTER_CREATURES = List.of(
            "corn_knight",
            "flame_imp",
            "plains_pup"
    );

    public static final List<String> STARTER_DECK_CARDS = List.of(
            "mon_corn_knight", "mon_corn_knight",
            "mon_flame_imp", "mon_flame_imp",
            "mon_plains_pup", "mon_plains_pup",
            "mon_swamp_toad",
            "mon_flame_drake",
            "spl_fireball", "spl_fireball",
            "spl_meteor_rain",
            "spl_zap_bolt",
            "buf_honey_heal", "buf_honey_heal",
            "buf_bark_shield"
    );

    private static final Map<String, Integer> STARTER_CARD_QUANTITIES = buildStarterCards();

    private final PlayerProgressionRepository progressionRepo;
    private final PlayerCreatureRepository creatureRepo;
    private final PlayerCardRepository cardRepo;
    private final PlayerDeckRepository deckRepo;

    public PlayerProvisioningService(
            PlayerProgressionRepository progressionRepo,
            PlayerCreatureRepository creatureRepo,
            PlayerCardRepository cardRepo,
            PlayerDeckRepository deckRepo
    ) {
        this.progressionRepo = progressionRepo;
        this.creatureRepo = creatureRepo;
        this.cardRepo = cardRepo;
        this.deckRepo = deckRepo;
    }

    @Transactional
    public PlayerProgression ensureProvisioned(UUID playerId, String displayName) {
        String safeName = (displayName == null || displayName.isBlank()) ? "CardWarPlayer" : displayName;
        return progressionRepo.findById(playerId)
                .map(existing -> {
                    if (!existing.getDisplayName().equals(safeName)) {
                        existing.setDisplayName(safeName);
                        existing.setUpdatedAt(Instant.now());
                        return progressionRepo.save(existing);
                    }
                    return existing;
                })
                .orElseGet(() -> provisionNewPlayer(playerId, safeName));
    }

    private PlayerProgression provisionNewPlayer(UUID playerId, String displayName) {
        PlayerProgression prog = progressionRepo.save(new PlayerProgression(playerId, displayName));

        for (String creatureCode : STARTER_CREATURES) {
            creatureRepo.save(new PlayerCreature(playerId, creatureCode));
        }

        for (Map.Entry<String, Integer> entry : STARTER_CARD_QUANTITIES.entrySet()) {
            cardRepo.save(new PlayerCard(playerId, entry.getKey(), entry.getValue()));
        }

        deckRepo.save(new PlayerDeck(
                playerId,
                "Starter Squad",
                STARTER_CREATURES,
                STARTER_DECK_CARDS,
                true
        ));
        return prog;
    }

    private static Map<String, Integer> buildStarterCards() {
        Map<String, Integer> map = new LinkedHashMap<>();
        map.put("mon_corn_knight", 3);
        map.put("mon_flame_imp", 3);
        map.put("mon_swamp_toad", 3);
        map.put("mon_plains_pup", 3);
        map.put("mon_flame_drake", 3);
        map.put("atk_claw_swipe", 3);
        map.put("atk_corn_smash", 3);
        map.put("atk_pierce_fang", 2);
        map.put("atk_flame_rush", 2);
        map.put("atk_vampiric_bite", 2);
        map.put("spl_fireball", 3);
        map.put("spl_meteor_rain", 2);
        map.put("spl_toxic_cloud", 2);
        map.put("spl_zap_bolt", 3);
        map.put("spl_acid_splash", 2);
        map.put("buf_honey_heal", 3);
        map.put("buf_bark_shield", 3);
        map.put("buf_battle_cry", 2);
        map.put("buf_team_bloom", 2);
        map.put("buf_tactical_prep", 2);
        return map;
    }
}
