# Card War PvP WebSocket Load Test

Runs a k6 WebSocket load test against `cardwar-backend` (`/api/v1/pvp/rooms` + `/ws/pvp?room=...`) and measures:
- `pvp_ws_cmd_latency_ms` (threshold: `p(95) < 250ms`)
- `pvp_ws_reconnect_success` (threshold: `rate > 0.95`)
- `pvp_ws_matches_completed`

## Prerequisites
- Start Card War backend (with `dev` profile enabled for `/api/v1/sessions/dev-login`):
  ```powershell
  mvn -f games/card-war/backend/pom.xml spring-boot:run "-Dspring-boot.run.profiles=dev"
  ```
- Install [k6](https://k6.io/docs/get-started/installation/).

## Run
```powershell
# Default: 100 concurrent VUs (200 simultaneous Host + Guest WebSockets)
k6 run games/card-war/loadtest/pvp-ws-loadtest.js
```

To target another host/LB or VU count:
```powershell
$env:CARDWAR_BASE_URL="http://localhost:8081"
$env:CARDWAR_MAX_VUS="200"
k6 run games/card-war/loadtest/pvp-ws-loadtest.js
```
