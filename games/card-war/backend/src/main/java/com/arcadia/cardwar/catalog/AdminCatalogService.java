package com.arcadia.cardwar.catalog;

import com.arcadia.cardwar.player.PlayerCard;
import com.arcadia.cardwar.player.PlayerCardRepository;
import com.arcadia.cardwar.player.PlayerCreature;
import com.arcadia.cardwar.player.PlayerCreatureRepository;
import com.arcadia.cardwar.player.PlayerProgression;
import com.arcadia.cardwar.player.PlayerProgressionRepository;
import com.arcadia.cardwar.shared.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

@Service
public class AdminCatalogService {

    private static final int DEFAULT_ADMIN_CARD_GRANT_QTY = 3;

    private final CardDefinitionRepository cardRepo;
    private final CreatureDefinitionRepository creatureRepo;
    private final PlayerProgressionRepository progressionRepo;
    private final PlayerCardRepository playerCardRepo;
    private final PlayerCreatureRepository playerCreatureRepo;

    public AdminCatalogService(
            CardDefinitionRepository cardRepo,
            CreatureDefinitionRepository creatureRepo,
            PlayerProgressionRepository progressionRepo,
            PlayerCardRepository playerCardRepo,
            PlayerCreatureRepository playerCreatureRepo
    ) {
        this.cardRepo = cardRepo;
        this.creatureRepo = creatureRepo;
        this.progressionRepo = progressionRepo;
        this.playerCardRepo = playerCardRepo;
        this.playerCreatureRepo = playerCreatureRepo;
    }

    @Transactional
    public AdminCardEntryResponse createCard(UpsertCardRequest request) {
        String code = request.code().trim();
        if (cardRepo.findByCode(code).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "Card Already Exists", "Card code already exists: " + code);
        }

        String cardType = normalizeCardType(request.cardType());
        CreatureDefinition savedCreature = null;
        if ("CREATURE".equals(cardType)) {
            savedCreature = upsertCreature(request, code, true);
        }

        CardDefinition card = new CardDefinition();
        card.setCode(code);
        applyCardFields(card, request, cardType, savedCreature != null ? savedCreature.getCode() : null);
        card.setCustom(true);
        card.setUpdatedAt(Instant.now());
        CardDefinition savedCard = cardRepo.save(card);

        grantToAllExistingPlayers(savedCard.getCode(), savedCreature != null ? savedCreature.getCode() : null);

        return new AdminCardEntryResponse(
                CatalogController.CardDto.from(savedCard),
                savedCreature != null ? CatalogController.CreatureDto.from(savedCreature) : null
        );
    }

    @Transactional
    public AdminCardEntryResponse updateCard(String pathCode, UpsertCardRequest request) {
        String code = pathCode.trim();
        CardDefinition card = cardRepo.findByCode(code)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Card Not Found", "Card does not exist: " + code));

        String cardType = normalizeCardType(request.cardType());
        CreatureDefinition savedCreature = null;
        if ("CREATURE".equals(cardType)) {
            String fallbackCreatureCode = extractCreatureCode(card.getEffectJson(), code);
            savedCreature = upsertCreature(request, fallbackCreatureCode, false);
        }

        applyCardFields(card, request, cardType, savedCreature != null ? savedCreature.getCode() : null);
        card.setCustom(true);
        card.setUpdatedAt(Instant.now());
        CardDefinition savedCard = cardRepo.save(card);

        grantToAllExistingPlayers(savedCard.getCode(), savedCreature != null ? savedCreature.getCode() : null);

        return new AdminCardEntryResponse(
                CatalogController.CardDto.from(savedCard),
                savedCreature != null ? CatalogController.CreatureDto.from(savedCreature) : null
        );
    }

    private CreatureDefinition upsertCreature(UpsertCardRequest request, String fallbackCode, boolean isNewCard) {
        CreaturePayload payload = request.creature();
        if (payload == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Creature Card", "Creature payload is required when cardType is CREATURE");
        }
        String creatureCode = (payload.code() != null && !payload.code().isBlank())
                ? payload.code().trim()
                : (fallbackCode.startsWith("mon_") ? fallbackCode.substring(4) : fallbackCode);

        CreatureDefinition creature = creatureRepo.findByCode(creatureCode).orElseGet(() -> {
            CreatureDefinition c = new CreatureDefinition();
            c.setCode(creatureCode);
            return c;
        });
        creature.setCustom(true);

        creature.setName(nonBlankOrDefault(payload.name(), request.name().trim()));
        creature.setFaction(nonBlankOrDefault(payload.faction(), "ĐỒNG BẰNG"));
        creature.setBaseHp(Math.max(1, payload.baseHp()));
        creature.setBaseAtk(Math.max(0, payload.baseAtk()));
        creature.setBaseDef(Math.max(0, payload.baseDef()));
        creature.setRarity(nonBlankOrDefault(payload.rarity(), nonBlankOrDefault(request.rarity(), "THƯỜNG")));
        creature.setSpriteKey(nonBlankOrDefault(payload.spriteKey(), creatureCode));
        creature.setPassiveCode(safeString(payload.passiveCode()));
        creature.setPassiveName(safeString(payload.passiveName()));
        creature.setPassiveDescription(safeString(payload.passiveDescription()));
        creature.setSkillCode(safeString(payload.skillCode()));
        creature.setSkillName(safeString(payload.skillName()));
        creature.setSkillDescription(safeString(payload.skillDescription()));
        creature.setSkillCondition(nonBlankOrDefault(payload.skillCondition(), "ALWAYS"));
        creature.setSkillSpec(payload.skillSpec() != null ? payload.skillSpec() : Map.of());
        creature.setPassiveSpec(payload.passiveSpec() != null ? payload.passiveSpec() : Map.of());
        creature.setArtworkPath(safeString(payload.artworkPath()));
        creature.setModelScaleLevel(payload.modelScaleLevel() != null ? Math.max(1, Math.min(20, payload.modelScaleLevel())) : 7);
        creature.setAnimIdle(payload.animIdle() != null ? payload.animIdle() : 1);
        creature.setAnimAttack(payload.animAttack() != null ? payload.animAttack() : 1);
        creature.setAnimHit(payload.animHit() != null ? payload.animHit() : 1);
        creature.setAnimDeath(payload.animDeath() != null ? payload.animDeath() : 1);
        creature.setAnimSkillReady(payload.animSkillReady() != null ? payload.animSkillReady() : 1);
        creature.setAnimSkillCast(payload.animSkillCast() != null ? payload.animSkillCast() : 1);
        creature.setAnimSummon(payload.animSummon() != null ? payload.animSummon() : 1);
        creature.setAnimBuff(payload.animBuff() != null ? payload.animBuff() : 1);

        return creatureRepo.save(creature);
    }

    private void applyCardFields(CardDefinition card, UpsertCardRequest request, String cardType, String creatureCode) {
        card.setName(request.name().trim());
        card.setCardType(cardType);
        card.setEnergyCost(0);
        card.setPower(Math.max(0, request.power()));
        card.setRarity(nonBlankOrDefault(request.rarity(), "THƯỜNG"));
        card.setArtworkKey(nonBlankOrDefault(request.artworkKey(), card.getCode()));
        card.setArtworkPath(safeString(request.artworkPath()));
        card.setDescription(safeString(request.description()));

        Map<String, Object> effect = new LinkedHashMap<>();
        if (request.effect() != null) {
            effect.putAll(request.effect());
        }
        if ("CREATURE".equals(cardType) && creatureCode != null) {
            effect.put("target", "EMPTY_LAND");
            effect.put("creatureCode", creatureCode);
        }
        card.setEffectJson(effect);
    }

    private void grantToAllExistingPlayers(String cardCode, String creatureCode) {
        List<PlayerProgression> players = progressionRepo.findAll();
        for (PlayerProgression player : players) {
            if (playerCardRepo.findByPlayerIdAndCardCode(player.getPlayerId(), cardCode).isEmpty()) {
                playerCardRepo.save(new PlayerCard(player.getPlayerId(), cardCode, DEFAULT_ADMIN_CARD_GRANT_QTY));
            }
            if (creatureCode != null && !playerCreatureRepo.existsByPlayerIdAndCreatureCode(player.getPlayerId(), creatureCode)) {
                playerCreatureRepo.save(new PlayerCreature(player.getPlayerId(), creatureCode));
            }
        }
    }

    private void grantCreatureToAllExistingPlayers(String creatureCode) {
        for (PlayerProgression player : progressionRepo.findAll()) {
            if (!playerCreatureRepo.existsByPlayerIdAndCreatureCode(player.getPlayerId(), creatureCode)) {
                playerCreatureRepo.save(new PlayerCreature(player.getPlayerId(), creatureCode));
            }
        }
    }

    private static String normalizeCardType(String raw) {
        String upper = raw == null ? "" : raw.trim().toUpperCase();
        if (!"CREATURE".equals(upper) && !"SPELL".equals(upper)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Card Type", "cardType must be CREATURE or SPELL");
        }
        return upper;
    }

    private static String extractCreatureCode(Map<String, Object> effectJson, String cardCode) {
        if (effectJson != null && effectJson.get("creatureCode") != null) {
            String s = String.valueOf(effectJson.get("creatureCode")).trim();
            if (!s.isEmpty()) {
                return s;
            }
        }
        return cardCode.startsWith("mon_") ? cardCode.substring(4) : cardCode;
    }

    private static String nonBlankOrDefault(String value, String fallback) {
        return (value != null && !value.isBlank()) ? value.trim() : fallback;
    }

    private static String safeString(String value) {
        return value == null ? "" : value.trim();
    }

    public record UpsertCardRequest(
            @NotBlank @Size(max = 64) String code,
            @NotBlank @Size(max = 100) String name,
            @NotBlank String cardType,
            @Min(0) int power,
            @Size(max = 24) String rarity,
            @Size(max = 64) String artworkKey,
            @Size(max = 255) String artworkPath,
            @Size(max = 255) String description,
            Map<String, Object> effect,
            @Valid CreaturePayload creature
    ) {}

    public record CreaturePayload(
            @Size(max = 64) String code,
            @Size(max = 100) String name,
            @Size(max = 32) String faction,
            @Min(1) int baseHp,
            @Min(0) int baseAtk,
            @Min(0) int baseDef,
            @Size(max = 24) String rarity,
            @Size(max = 64) String spriteKey,
            @Size(max = 64) String passiveCode,
            @Size(max = 100) String passiveName,
            @Size(max = 255) String passiveDescription,
            @Size(max = 64) String skillCode,
            @Size(max = 100) String skillName,
            @Size(max = 255) String skillDescription,
            @Size(max = 64) String skillCondition,
            Map<String, Object> skillSpec,
            Map<String, Object> passiveSpec,
            @Size(max = 255) String artworkPath,
            Integer modelScaleLevel,
            Integer animIdle,
            Integer animAttack,
            Integer animHit,
            Integer animDeath,
            Integer animSkillReady,
            Integer animSkillCast,
            Integer animSummon,
            Integer animBuff
    ) {}

    public record AdminCardEntryResponse(
            CatalogController.CardDto card,
            CatalogController.CreatureDto creature
    ) {}
}
