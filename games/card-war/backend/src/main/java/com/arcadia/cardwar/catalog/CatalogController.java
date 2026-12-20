package com.arcadia.cardwar.catalog;

import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/catalog")
public class CatalogController {

    private final CreatureDefinitionRepository creatureRepo;
    private final CardDefinitionRepository cardRepo;
    private final StageDefinitionRepository stageRepo;
    private final BattlefieldMapRepository mapRepo;

    public CatalogController(
            CreatureDefinitionRepository creatureRepo,
            CardDefinitionRepository cardRepo,
            StageDefinitionRepository stageRepo,
            BattlefieldMapRepository mapRepo
    ) {
        this.creatureRepo = creatureRepo;
        this.cardRepo = cardRepo;
        this.stageRepo = stageRepo;
        this.mapRepo = mapRepo;
    }

    @GetMapping
    public CatalogResponse getCatalog() {
        List<CreatureDto> creatures = creatureRepo.findAllByOrderByIdAsc().stream()
                .map(CreatureDto::from)
                .toList();

        List<CardDto> cards = cardRepo.findAllByOrderByIdAsc().stream()
                .map(CardDto::from)
                .toList();

        List<StageDto> stages = stageRepo.findAllByOrderByIdAsc().stream()
                .map(s -> new StageDto(
                        s.getCode(), s.getName(), s.getDifficulty(), s.getSubtitle(),
                        s.getEnemyCreatures(), s.getEnemyDeck(), s.getRewardExp(), s.getRewardGold()
                ))
                .toList();

        List<BattlefieldMapDto> maps = mapRepo.findAllByOrderByIdAsc().stream()
                .map(BattlefieldMapDto::from)
                .toList();

        return new CatalogResponse(creatures, cards, stages, maps);
    }

    public record CatalogResponse(
            List<CreatureDto> creatures,
            List<CardDto> cards,
            List<StageDto> stages,
            List<BattlefieldMapDto> maps
    ) {}

    public record CreatureDto(
            String code, String name, String faction,
            int baseHp, int baseAtk, int baseDef,
            String rarity, String spriteKey, String passiveCode,
            String passiveName, String passiveDescription,
            String skillCode, String skillName, String skillDescription,
            String skillCondition, Map<String, Object> skillSpec, Map<String, Object> passiveSpec,
            String artworkPath, int modelScaleLevel,
            int animIdle, int animAttack, int animHit, int animDeath,
            int animSkillReady, int animSkillCast,
            int animSummon, int animBuff,
            boolean isCustom
    ) {
        public static CreatureDto from(CreatureDefinition c) {
            return new CreatureDto(
                    c.getCode(), c.getName(), c.getFaction(),
                    c.getBaseHp(), c.getBaseAtk(), c.getBaseDef(),
                    c.getRarity(), c.getSpriteKey(), c.getPassiveCode(),
                    c.getPassiveName(), c.getPassiveDescription(),
                    c.getSkillCode(), c.getSkillName(), c.getSkillDescription(),
                    c.getSkillCondition(), c.getSkillSpec(), c.getPassiveSpec(),
                    c.getArtworkPath(), c.getModelScaleLevel(),
                    c.getAnimIdle(), c.getAnimAttack(), c.getAnimHit(), c.getAnimDeath(),
                    c.getAnimSkillReady(), c.getAnimSkillCast(),
                    c.getAnimSummon(), c.getAnimBuff(),
                    c.isCustom()
            );
        }
    }

    public record CardDto(
            String code, String name, String cardType,
            int energyCost, int power, Map<String, Object> effect,
            String rarity, String artworkKey, String artworkPath,
            String description, boolean isCustom
    ) {
        public static CardDto from(CardDefinition c) {
            return new CardDto(
                    c.getCode(), c.getName(), c.getCardType(),
                    c.getEnergyCost(), c.getPower(), c.getEffectJson(),
                    c.getRarity(), c.getArtworkKey(), c.getArtworkPath(),
                    c.getDescription(), c.isCustom()
            );
        }
    }

    public record StageDto(
            String code, String name, String difficulty, String subtitle,
            List<String> enemyCreatures, List<String> enemyDeck, int rewardExp, int rewardGold
    ) {}

    public record BattlefieldMapDto(
            String code,
            String name,
            Map<String, Object> layout,
            boolean isDefault
    ) {
        public static BattlefieldMapDto from(BattlefieldMapDefinition m) {
            return new BattlefieldMapDto(m.getCode(), m.getName(), m.getLayoutJson(), m.isDefaultMap());
        }
    }
}
