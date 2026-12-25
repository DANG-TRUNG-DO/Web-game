package com.arcadia.cardwar.player;

import com.arcadia.cardwar.catalog.CardDefinition;
import com.arcadia.cardwar.catalog.CardDefinitionRepository;
import com.arcadia.cardwar.catalog.CreatureDefinition;
import com.arcadia.cardwar.catalog.CreatureDefinitionRepository;
import com.arcadia.cardwar.shared.ApiException;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

@Service
public class DeckService {

    public static final int REQUIRED_CREATURES = 3;
    public static final int MIN_REQUIRED_CARDS = 15;
    public static final int MAX_ALLOWED_CARDS = 60;
    public static final int MAX_COPIES_PER_CARD = 3;

    private final PlayerDeckRepository deckRepo;
    private final CreatureDefinitionRepository creatureDefRepo;
    private final CardDefinitionRepository cardDefRepo;

    public DeckService(
            PlayerDeckRepository deckRepo,
            CreatureDefinitionRepository creatureDefRepo,
            CardDefinitionRepository cardDefRepo
    ) {
        this.deckRepo = deckRepo;
        this.creatureDefRepo = creatureDefRepo;
        this.cardDefRepo = cardDefRepo;
    }

    @Transactional
    public DeckDto updateDeck(UUID playerId, UUID deckId, UpdateDeckRequest request) {
        PlayerDeck deck = deckRepo.findByIdAndPlayerId(deckId, playerId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "Deck Not Found", "Deck does not exist for player"));

        if (!deck.getVersion().equals(request.version())) {
            throw new ApiException(
                    HttpStatus.CONFLICT,
                    "Version Conflict",
                    "Deck version mismatch: expected " + deck.getVersion() + " but received " + request.version()
            );
        }

        validateCreatures(request.creatureCodes());
        validateCards(request.cardCodes());

        deck.setName(request.name().trim());
        deck.setCreatureCodes(request.creatureCodes());
        deck.setCardCodes(request.cardCodes());
        deck.setUpdatedAt(Instant.now());

        PlayerDeck saved = deckRepo.saveAndFlush(deck);
        return DeckDto.from(saved);
    }

    private void validateCreatures(List<String> creatureCodes) {
        if (creatureCodes == null || creatureCodes.size() != REQUIRED_CREATURES) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Deck must contain exactly 3 creatures");
        }
        Set<String> unique = new HashSet<>(creatureCodes);
        if (unique.size() != REQUIRED_CREATURES) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Deck creatures must be unique");
        }
        Set<String> validCreatures = new HashSet<>();
        for (CreatureDefinition cd : creatureDefRepo.findAll()) {
            validCreatures.add(cd.getCode());
        }
        for (String code : creatureCodes) {
            if (!validCreatures.contains(code)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Unknown creature in catalog: " + code);
            }
        }
    }

    private void validateCards(List<String> cardCodes) {
        if (cardCodes == null || cardCodes.size() < MIN_REQUIRED_CARDS || cardCodes.size() > MAX_ALLOWED_CARDS) {
            throw new ApiException(
                    HttpStatus.BAD_REQUEST,
                    "Invalid Deck",
                    "Deck must contain between " + MIN_REQUIRED_CARDS + " and " + MAX_ALLOWED_CARDS + " cards"
            );
        }
        Set<String> validCards = new HashSet<>();
        for (CardDefinition cd : cardDefRepo.findAll()) {
            validCards.add(cd.getCode());
        }
        Map<String, Integer> counts = new HashMap<>();
        for (String code : cardCodes) {
            if (!validCards.contains(code)) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Unknown card in catalog: " + code);
            }
            int next = counts.merge(code, 1, Integer::sum);
            if (next > MAX_COPIES_PER_CARD) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "Invalid Deck", "Maximum 3 copies allowed per card: " + code);
            }
        }
    }

    public record UpdateDeckRequest(
            @NotBlank @Size(max = 80) String name,
            @NotNull @Size(min = 3, max = 3) List<String> creatureCodes,
            @NotNull @Size(min = 15, max = 60) List<String> cardCodes,
            @NotNull Long version
    ) {}

    public record DeckDto(
            UUID id,
            String name,
            List<String> creatureCodes,
            List<String> cardCodes,
            boolean active,
            long version,
            Instant updatedAt
    ) {
        public static DeckDto from(PlayerDeck d) {
            return new DeckDto(
                    d.getId(),
                    d.getName(),
                    List.copyOf(d.getCreatureCodes()),
                    List.copyOf(d.getCardCodes()),
                    d.isActive(),
                    d.getVersion(),
                    d.getUpdatedAt()
            );
        }
    }
}
