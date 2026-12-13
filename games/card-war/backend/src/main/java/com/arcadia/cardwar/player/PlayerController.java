package com.arcadia.cardwar.player;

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
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/player")
public class PlayerController {

    private final PlayerProvisioningService provisioningService;
    private final PlayerCreatureRepository creatureRepo;
    private final PlayerCardRepository cardRepo;
    private final PlayerDeckRepository deckRepo;
    private final DeckService deckService;

    public PlayerController(
            PlayerProvisioningService provisioningService,
            PlayerCreatureRepository creatureRepo,
            PlayerCardRepository cardRepo,
            PlayerDeckRepository deckRepo,
            DeckService deckService
    ) {
        this.provisioningService = provisioningService;
        this.creatureRepo = creatureRepo;
        this.cardRepo = cardRepo;
        this.deckRepo = deckRepo;
        this.deckService = deckService;
    }

    @GetMapping("/state")
    public PlayerStateResponse getPlayerState(@AuthenticationPrincipal GamePrincipal principal) {
        PlayerProgression prog = provisioningService.ensureProvisioned(principal.playerId(), principal.displayName());
        List<OwnedCreatureDto> creatures = creatureRepo.findByPlayerIdOrderByUnlockedAtAsc(principal.playerId()).stream()
                .map(c -> new OwnedCreatureDto(c.getCreatureCode(), c.getLevel()))
                .toList();
        List<OwnedCardDto> cards = cardRepo.findByPlayerIdOrderByCardCodeAsc(principal.playerId()).stream()
                .map(c -> new OwnedCardDto(c.getCardCode(), c.getQuantity()))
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
