# Arcadia `postMessage` Integration Protocol v1.0

> **Status:** FROZEN (Phase 0)  
> **Scope:** Cross-origin communication between **Platform Web (Host)** and **Independent Game Client (`iframe`)**.

---

## 1. Envelope Format
Every message sent in either direction **must** be a JSON object with this exact top-level structure:

```json
{
  "protocolVersion": "1.0",
  "type": "GAME_READY | LAUNCH_TICKET | SESSION_ESTABLISHED | SESSION_ERROR | GAME_EVENT",
  "timestamp": "2026-12-13T00:00:00.000Z",
  "payload": {}
}
```

---

## 2. Security Requirements (Mandatory on Both Sides)
1. **Host (Platform Web):**
   - Must validate `event.origin === expectedGameOrigin` (exact match, never `*`).
   - Must validate `event.source === iframeElement.contentWindow`.
   - Must send `LAUNCH_TICKET` with `targetOrigin = expectedGameOrigin` (never `*`).
   - Must **never** send Keycloak OIDC Access Tokens or Refresh Tokens into the `iframe`.
2. **Game Client (`iframe`):**
   - Must validate `event.origin` against an allow-list of trusted Platform origins (or `document.referrer` origin in dev).
   - Must validate `event.source === window.parent`.
   - Must send messages to `window.parent.postMessage(msg, trustedParentOrigin)` (or `*` only for initial `GAME_READY` if parent origin is discovered via `document.referrer`, then lock to `event.origin` of `LAUNCH_TICKET`).

---

## 3. Message Types & Handshake Sequence

```text
Platform Web (Host)                                Game Client (iframe)
       │                                                    │
       │─────── 1. Mount <iframe src="gameUrl"> ───────────▶│
       │                                                    │
       │◀────── 2. GAME_READY ──────────────────────────────│
       │                                                    │
       │─────── 3. LAUNCH_TICKET ──────────────────────────▶│
       │                                                    │──▶ POST /api/v1/sessions/exchange
       │                                                    │    (Game Backend <-> Platform B2B)
       │◀────── 4a. SESSION_ESTABLISHED ────────────────────│
       │    OR                                              │
       │◀────── 4b. SESSION_ERROR ──────────────────────────│
```

### 3.1. `GAME_READY` (Game → Host)
Sent once the game engine has initialized and is ready to receive a launch ticket.
```json
{
  "protocolVersion": "1.0",
  "type": "GAME_READY",
  "timestamp": "2026-12-13T00:00:00.000Z",
  "payload": {
    "gameSlug": "card-war",
    "clientVersion": "0.1.0"
  }
}
```

### 3.2. `LAUNCH_TICKET` (Host → Game)
Sent by Platform Web in response to `GAME_READY`.
```json
{
  "protocolVersion": "1.0",
  "type": "LAUNCH_TICKET",
  "timestamp": "2026-12-13T00:00:01.000Z",
  "payload": {
    "launchId": "550e8400-e29b-41d4-a716-446655440000",
    "ticket": "opaque-single-use-random-token",
    "expiresAt": "2026-12-13T00:01:01.000Z"
  }
}
```

### 3.3. `SESSION_ESTABLISHED` (Game → Host)
Sent after Game Backend successfully redeems the ticket and issues a Game-Scoped JWT.
```json
{
  "protocolVersion": "1.0",
  "type": "SESSION_ESTABLISHED",
  "timestamp": "2026-12-13T00:00:02.000Z",
  "payload": {
    "playerId": "11111111-2222-3333-4444-555555555555",
    "displayName": "PlayerOne"
  }
}
```

### 3.4. `SESSION_ERROR` (Game → Host)
Sent if ticket exchange fails or times out.
```json
{
  "protocolVersion": "1.0",
  "type": "SESSION_ERROR",
  "timestamp": "2026-12-13T00:00:02.000Z",
  "payload": {
    "code": "TICKET_EXPIRED | TICKET_INVALID | BACKEND_UNAVAILABLE",
    "message": "Human-readable error summary"
  }
}
```

### 3.5. `GAME_EVENT` (Game → Host, Optional)
Informational UI events (e.g., match started/ended) for host notifications. Never trusted for authoritative scoring.
```json
{
  "protocolVersion": "1.0",
  "type": "GAME_EVENT",
  "timestamp": "2026-12-13T00:03:00.000Z",
  "payload": {
    "event": "MATCH_COMPLETED",
    "data": { "result": "WIN" }
  }
}
```
