package com.arcadia.cardwar.player;

import com.arcadia.cardwar.catalog.CardDefinitionRepository;
import com.arcadia.cardwar.catalog.CreatureDefinitionRepository;
import com.arcadia.cardwar.security.GamePrincipal;
import jakarta.validation.Valid;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

@RestController
@RequestMapping("/api/v1/player")
public class PlayerController {

    private final PlayerProvisioningService provisioningService;
    private final PlayerCreatureRepository creatureRepo;
    private final PlayerDeckRepository deckRepo;
    private final CreatureDefinitionRepository creatureDefRepo;
    private final CardDefinitionRepository cardDefRepo;
    private final DeckService deckService;

    public PlayerController(
            PlayerProvisioningService provisioningService,
            PlayerCreatureRepository creatureRepo,
            PlayerDeckRepository deckRepo,
            CreatureDefinitionRepository creatureDefRepo,
            CardDefinitionRepository cardDefRepo,
            DeckService deckService
    ) {
        this.provisioningService = provisioningService;
        this.creatureRepo = creatureRepo;
        this.deckRepo = deckRepo;
        this.creatureDefRepo = creatureDefRepo;
        this.cardDefRepo = cardDefRepo;
        this.deckService = deckService;
    }

    @GetMapping("/state")
    public PlayerStateResponse getPlayerState(@AuthenticationPrincipal GamePrincipal principal) {
        PlayerProgression prog = provisioningService.ensureProvisioned(principal.playerId(), principal.displayName());
        Map<String, Integer> levelsByCreature = creatureRepo.findByPlayerIdOrderByUnlockedAtAsc(principal.playerId()).stream()
                .collect(Collectors.toMap(PlayerCreature::getCreatureCode, PlayerCreature::getLevel, (a, b) -> a));

        // Every player shares the exact same 100%-unlocked catalog (all creatures + x3 of every card)
        List<OwnedCreatureDto> creatures = creatureDefRepo.findAllByOrderByIdAsc().stream()
                .map(c -> new OwnedCreatureDto(c.getCode(), levelsByCreature.getOrDefault(c.getCode(), 1)))
                .toList();
        List<OwnedCardDto> cards = cardDefRepo.findAllByOrderByIdAsc().stream()
                .map(c -> new OwnedCardDto(c.getCode(), DeckService.MAX_COPIES_PER_CARD))
                .toList();
        List<DeckService.DeckDto> decks = deckRepo.findByPlayerIdOrderByUpdatedAtDesc(principal.playerId()).stream()
                .map(DeckService.DeckDto::from)
                .toList();

        return new PlayerStateResponse(
                prog.getPlayerId(),
                prog.getDisplayName(),
                principal.roles(),
                prog.getLevel(),
                prog.getExp(),
                prog.getGold(),
                creatures,
                cards,
                decks
        );
    }

    @PutMapping("/decks/{deckId}")
    public DeckService.DeckDto updateDeck(
            @AuthenticationPrincipal GamePrincipal principal,
            @PathVariable UUID deckId,
            @Valid @RequestBody DeckService.UpdateDeckRequest request
    ) {
        return deckService.updateDeck(principal.playerId(), deckId, request);
    }

    public record PlayerStateResponse(
            UUID playerId,
            String displayName,
            List<String> roles,
            int level,
            int exp,
            int gold,
            List<OwnedCreatureDto> creatures,
            List<OwnedCardDto> cards,
            List<DeckService.DeckDto> decks
    ) {}

    public record OwnedCreatureDto(String creatureCode, int level) {}

    public record OwnedCardDto(String cardCode, int quantity) {}
}
