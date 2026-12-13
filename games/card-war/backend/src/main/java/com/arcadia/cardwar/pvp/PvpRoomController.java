package com.arcadia.cardwar.pvp;

import com.arcadia.cardwar.security.GamePrincipal;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/pvp/rooms")
public class PvpRoomController {

    private final PvpRoomService roomService;

    public PvpRoomController(PvpRoomService roomService) {
        this.roomService = roomService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public PvpRoomService.RoomView createRoom(
            @AuthenticationPrincipal GamePrincipal principal,
            @RequestBody(required = false) CreateRoomRequest request
    ) {
        UUID deckId = request != null ? request.deckId() : null;
        return roomService.createRoom(principal.playerId(), deckId);
    }

    @PostMapping("/join")
    public PvpRoomService.RoomView joinRoom(
            @AuthenticationPrincipal GamePrincipal principal,
            @RequestBody JoinRoomRequest request
    ) {
        return roomService.joinRoom(
                principal.playerId(),
                request != null ? request.roomCode() : null,
                request != null ? request.deckId() : null
        );
    }

    @GetMapping("/{roomCode}")
    public PvpRoomService.RoomView getRoom(@PathVariable String roomCode) {
        return roomService.getActiveRoom(roomCode);
    }

    @DeleteMapping("/{roomCode}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void cancelRoom(
            @AuthenticationPrincipal GamePrincipal principal,
            @PathVariable String roomCode
    ) {
        roomService.cancelRoom(principal.playerId(), roomCode);
    }

    public record CreateRoomRequest(UUID deckId) {}

    public record JoinRoomRequest(String roomCode, UUID deckId) {}
}
