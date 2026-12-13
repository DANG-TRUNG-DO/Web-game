import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate } from 'k6/metrics';

/**
 * Scenario 2: Mixed Traffic (200-500 VUs across Catalog, Leaderboard, Profile, and Launch Ticket)
 * If KEYCLOAK_URL / USERNAME / PASSWORD are provided, setup() obtains an OIDC token via Direct Access Grant.
 */
const BASE_URL = __ENV.BASE_URL || 'http://localhost:8080';
const KEYCLOAK_TOKEN_URL =
  __ENV.KEYCLOAK_TOKEN_URL || 'http://localhost:8180/realms/arcadia/protocol/openid-connect/token';
const CLIENT_ID = __ENV.KEYCLOAK_CLIENT_ID || 'arcadia-web';
const USERNAME = __ENV.USERNAME || 'player1';
const PASSWORD = __ENV.PASSWORD || 'player123';
const PEAK_VUS = Number(__ENV.PEAK_VUS || 300);
const STAGE_HOLD = __ENV.STAGE_HOLD || '1m';

const mixedErrorRate = new Rate('mixed_unexpected_error_rate');

export const options = {
  stages: [
    { duration: '20s', target: Math.min(200, PEAK_VUS) },
    { duration: STAGE_HOLD, target: PEAK_VUS },
    { duration: '20s', target: 0 },
  ],
  thresholds: {
    mixed_unexpected_error_rate: ['rate<0.01'],
    'http_req_duration{endpoint:catalog}': ['p(95)<200'],
    'http_req_duration{endpoint:launch}': ['p(95)<300'],
  },
};

export function setup() {
  if (__ENV.BEARER_TOKEN) {
    return { token: __ENV.BEARER_TOKEN };
  }

  const res = http.post(
    KEYCLOAK_TOKEN_URL,
    {
      grant_type: 'password',
      client_id: CLIENT_ID,
      username: USERNAME,
      password: PASSWORD,
    },
    { headers: { 'Content-Type': 'application/x-www-form-urlencoded' } },
  );

  if (res.status === 200) {
    return { token: res.json('access_token') };
  }
  console.warn(`Keycloak token fetch skipped/failed (status=${res.status}); running public traffic only.`);
  return { token: null };
}

export default function (data) {
  const roll = Math.random();

  if (roll < 0.65 || !data.token) {
    // 65% Catalog & Leaderboard browse
    const res = http.get(`${BASE_URL}/api/v1/games?limit=20`, {
      tags: { endpoint: 'catalog' },
    });
    const ok = check(res, { 'catalog 200': (r) => r.status === 200 });
    mixedErrorRate.add(!ok);

    const lb = http.get(`${BASE_URL}/api/v1/games/card-war/leaderboard?limit=10`, {
      tags: { endpoint: 'leaderboard' },
    });
    const lbOk = check(lb, { 'leaderboard 200': (r) => r.status === 200 });
    mixedErrorRate.add(!lbOk);
  } else if (roll < 0.85) {
    // 20% Authenticated Player Profile & Activity
    const headers = { Authorization: `Bearer ${data.token}` };
    const profileRes = http.get(`${BASE_URL}/api/v1/players/me`, {
      headers,
      tags: { endpoint: 'profile' },
    });
    const ok = check(profileRes, { 'profile 200': (r) => r.status === 200 });
    mixedErrorRate.add(!ok);
  } else {
    // 15% Game Launch (201 Created or 429 Too Many Requests when rate-limited per user)
    const headers = { Authorization: `Bearer ${data.token}` };
    const launchRes = http.post(`${BASE_URL}/api/v1/games/mock-game/launch`, null, {
      headers,
      tags: { endpoint: 'launch' },
    });
    const ok = check(launchRes, {
      'launch 201 or 429': (r) => r.status === 201 || r.status === 429,
    });
    mixedErrorRate.add(!ok);
  }

  sleep(0.15);
}
