import http from 'k6/http';
import { WebSocket } from 'k6/experimental/websockets';
import { check } from 'k6';
import { Counter, Rate, Trend } from 'k6/metrics';

const BASE_URL = __ENV.CARDWAR_BASE_URL || 'http://localhost:8081';
const WS_BASE_URL = BASE_URL.replace(/^http/, 'ws');
const MAX_VUS = Number(__ENV.CARDWAR_MAX_VUS || 100);

const cmdLatencyMs = new Trend('pvp_ws_cmd_latency_ms', true);
const reconnectRate = new Rate('pvp_ws_reconnect_success');
const matchTurnsCounter = new Counter('pvp_ws_turns_completed');

export const options = {
  scenarios: {
    concurrent_pvp_matches: {
      executor: 'ramping-vus',
      startVUs: 5,
      stages: [
        { duration: '20s', target: Math.max(10, Math.floor(MAX_VUS / 2)) },
        { duration: '45s', target: MAX_VUS },
        { duration: '15s', target: 0 },
      ],
      gracefulRampDown: '15s',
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
  if (!check(createRes, { 'create room 201': (r) => r.status === 201 })) return;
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
  if (!check(joinRes, { 'join room 200': (r) => r.status === 200 })) return;

  const wsUrl = `${WS_BASE_URL}/ws/pvp?room=${roomCode}`;
  const hostWs = new WebSocket(wsUrl);
  const guestWs = new WebSocket(wsUrl);

  let hostStep = 0;
  let guestStep = 0;
  const pendingSentAt = {};

  function sendMeasured(sock, payload) {
    pendingSentAt[payload.cmdId] = Date.now();
    sock.send(JSON.stringify(payload));
  }

  hostWs.addEventListener('open', () => {
    hostWs.send(JSON.stringify({ type: 'AUTH', token: hostSession.accessToken, roomCode }));
  });

  guestWs.addEventListener('open', () => {
    guestWs.send(JSON.stringify({ type: 'AUTH', token: guestSession.accessToken, roomCode }));
  });

  hostWs.addEventListener('message', (e) => {
    const msg = JSON.parse(e.data);
    if (msg.cmdId && pendingSentAt[msg.cmdId]) {
      cmdLatencyMs.add(Date.now() - pendingSentAt[msg.cmdId]);
      delete pendingSentAt[msg.cmdId];
    }
    if (msg.type === 'AUTH_OK') {
      hostWs.send(JSON.stringify({ type: 'SET_READY', ready: true }));
    } else if (msg.type === 'MATCH_STARTED') {
      const entries = msg.snapshot?.myHandEntries || [];
      const firstCreature = entries.find((c) => String(c.cardCode).startsWith('mon_'));
      if (firstCreature) {
        hostStep = 1;
        sendMeasured(hostWs, {
          type: 'SUMMON_CREATURE',
          cmdId: `h_${vuId}_1`,
          handIndex: 0,
          cardInstanceId: firstCreature.instanceId,
          landIndex: 0,
        });
      } else {
        hostStep = 3;
        sendMeasured(hostWs, { type: 'END_TURN', cmdId: `h_${vuId}_3` });
      }
    } else if (msg.type === 'ACTION_RESULT' && msg.snapshot?.isMyTurn) {
      if (hostStep === 1) {
        hostStep = 2;
        sendMeasured(hostWs, { type: 'ATTACK_ALL', cmdId: `h_${vuId}_2` });
      } else if (hostStep === 2) {
        hostStep = 3;
        sendMeasured(hostWs, { type: 'END_TURN', cmdId: `h_${vuId}_3` });
        matchTurnsCounter.add(1);
      }
    }
  });

  guestWs.addEventListener('message', (e) => {
    const msg = JSON.parse(e.data);
    if (msg.cmdId && pendingSentAt[msg.cmdId]) {
      cmdLatencyMs.add(Date.now() - pendingSentAt[msg.cmdId]);
      delete pendingSentAt[msg.cmdId];
    }
    if (msg.type === 'AUTH_OK') {
      guestWs.send(JSON.stringify({ type: 'SET_READY', ready: true }));
    } else if (msg.type === 'ACTION_RESULT' && msg.snapshot?.isMyTurn) {
      if (guestStep === 0) {
        guestStep = 1;
        sendMeasured(guestWs, { type: 'END_TURN', cmdId: `g_${vuId}_1` });
        matchTurnsCounter.add(1);
        // Test live reconnect on host after guest finishes turn
        hostWs.close();
        const reconnWs = new WebSocket(wsUrl);
        let reconnOk = false;
        reconnWs.addEventListener('open', () => {
          reconnWs.send(JSON.stringify({ type: 'AUTH', token: hostSession.accessToken, roomCode }));
        });
        reconnWs.addEventListener('message', (re) => {
          const rmsg = JSON.parse(re.data);
          if (rmsg.type === 'STATE_SNAPSHOT') {
            reconnOk = true;
            reconnectRate.add(true);
            reconnWs.send(JSON.stringify({ type: 'SURRENDER', cmdId: `h_${vuId}_surr` }));
            reconnWs.close();
            guestWs.close();
          }
        });
        setTimeout(() => {
          if (!reconnOk) {
            reconnectRate.add(false);
            reconnWs.close();
            guestWs.close();
          }
        }, 4000);
      }
    }
  });

  setTimeout(() => {
    hostWs.close();
    guestWs.close();
  }, 12000);
}
