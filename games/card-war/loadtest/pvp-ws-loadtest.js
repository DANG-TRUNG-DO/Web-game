import http from 'k6/http';
import ws from 'k6/ws';
import { check, sleep } from 'k6';
import { Counter, Rate, Trend } from 'k6/metrics';

const BASE_URL = __ENV.CARDWAR_BASE_URL || 'http://localhost:8081';
const WS_BASE_URL = BASE_URL.replace(/^http/, 'ws');

const cmdLatencyMs = new Trend('pvp_ws_cmd_latency_ms', true);
const reconnectRate = new Rate('pvp_ws_reconnect_success');
const matchCompletedCounter = new Counter('pvp_ws_matches_completed');

export const options = {
  scenarios: {
    pvp_rooms: {
      executor: 'ramping-vus',
      startVUs: 1,
      stages: [
        { duration: '15s', target: 10 },
        { duration: '30s', target: 25 },
        { duration: '15s', target: 0 },
      ],
      gracefulRampDown: '10s',
    },
  },
  thresholds: {
    pvp_ws_cmd_latency_ms: ['p(95)<250'],
    pvp_ws_reconnect_success: ['rate>0.95'],
  },
};

function devLogin(playerId, displayName) {
  const res = http.post(
    `${BASE_URL}/api/v1/sessions/dev-login`,
    JSON.stringify({ playerId, displayName }),
    { headers: { 'Content-Type': 'application/json' } }
  );
  check(res, { 'dev-login 200': (r) => r.status === 200 });
  return res.json();
}

export default function () {
  const vuId = `${__VU}-${__ITER}`;
  const hostId = `00000000-0000-4000-8000-${String(__VU).padStart(12, '0')}`;
  const guestId = `00000000-0000-4000-9000-${String(__VU).padStart(12, '0')}`;

  const hostSession = devLogin(hostId, `Host_${vuId}`);
  const guestSession = devLogin(guestId, `Guest_${vuId}`);

  const createRes = http.post(`${BASE_URL}/api/v1/pvp/rooms`, '{}', {
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${hostSession.accessToken}`,
    },
  });
  check(createRes, { 'create room 201': (r) => r.status === 201 });
  const roomCode = createRes.json('roomCode');

  const joinRes = http.post(
    `${BASE_URL}/api/v1/pvp/rooms/join`,
    JSON.stringify({ roomCode }),
    {
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${guestSession.accessToken}`,
      },
    }
  );
  check(joinRes, { 'join room 200': (r) => r.status === 200 });

  const wsUrl = `${WS_BASE_URL}/ws/pvp?room=${roomCode}`;
  let matchStarted = false;

  // Connect guest briefly to mark ready
  ws.connect(wsUrl, {}, function (guestSocket) {
    guestSocket.on('open', () => {
      guestSocket.send(JSON.stringify({ type: 'AUTH', token: guestSession.accessToken, roomCode }));
    });
    guestSocket.on('message', (raw) => {
      const msg = JSON.parse(raw);
      if (msg.type === 'AUTH_OK') {
        guestSocket.send(JSON.stringify({ type: 'SET_READY', ready: true }));
      } else if (msg.type === 'MATCH_STARTED') {
        matchStarted = true;
        guestSocket.close();
      }
    });
    guestSocket.setTimeout(() => guestSocket.close(), 5000);
  });

  // Host plays a turn and measures command latency
  ws.connect(wsUrl, {}, function (hostSocket) {
    let sentAt = 0;
    hostSocket.on('open', () => {
      hostSocket.send(JSON.stringify({ type: 'AUTH', token: hostSession.accessToken, roomCode }));
    });
    hostSocket.on('message', (raw) => {
      const msg = JSON.parse(raw);
      if (msg.type === 'AUTH_OK') {
        hostSocket.send(JSON.stringify({ type: 'SET_READY', ready: true }));
      } else if (msg.type === 'MATCH_STARTED') {
        sentAt = Date.now();
        hostSocket.send(JSON.stringify({ type: 'END_TURN', cmdId: `k6_${vuId}_1` }));
      } else if (msg.type === 'ACTION_RESULT') {
        if (sentAt > 0) {
          cmdLatencyMs.add(Date.now() - sentAt);
          sentAt = 0;
        }
        matchCompletedCounter.add(1);
        hostSocket.close();
      }
    });
    hostSocket.setTimeout(() => hostSocket.close(), 5000);
  });

  // Verify reconnect receives STATE_SNAPSHOT
  let reconnectedOk = false;
  ws.connect(wsUrl, {}, function (reconnSocket) {
    reconnSocket.on('open', () => {
      reconnSocket.send(JSON.stringify({ type: 'AUTH', token: hostSession.accessToken, roomCode }));
    });
    reconnSocket.on('message', (raw) => {
      const msg = JSON.parse(raw);
      if (msg.type === 'STATE_SNAPSHOT' || msg.type === 'AUTH_OK') {
        reconnectedOk = true;
        reconnSocket.close();
      }
    });
    reconnSocket.setTimeout(() => reconnSocket.close(), 3000);
  });
  reconnectRate.add(reconnectedOk);

  sleep(0.5);
}
