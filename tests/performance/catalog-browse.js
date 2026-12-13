import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend } from 'k6/metrics';

/**
 * Scenario 1: Game Catalog Browse (Before vs After Redis Cache-Aside)
 * Default: 100 VUs for 5m (override with -e VUS=100 -e DURATION=30s)
 */
const BASE_URL = __ENV.BASE_URL || 'http://localhost:8080';
const VUS = Number(__ENV.VUS || 100);
const DURATION = __ENV.DURATION || '5m';

const catalogErrorRate = new Rate('catalog_error_rate');
const catalogListLatency = new Trend('catalog_list_latency_ms', true);
const catalogSlugLatency = new Trend('catalog_slug_latency_ms', true);

export const options = {
  scenarios: {
    catalog_browse: {
      executor: 'constant-vus',
      vus: VUS,
      duration: DURATION,
    },
  },
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<200'],
    catalog_error_rate: ['rate<0.01'],
  },
};

const QUERIES = [
  '/api/v1/games?limit=20',
  '/api/v1/games?genre=Strategy&limit=20',
  '/api/v1/games?genre=Arcade&limit=20',
  '/api/v1/games?q=card&limit=20',
];

const SLUGS = ['card-war', 'mock-game'];

export default function () {
  const listPath = QUERIES[Math.floor(Math.random() * QUERIES.length)];
  const listRes = http.get(`${BASE_URL}${listPath}`, {
    tags: { endpoint: 'list_games' },
  });
  catalogListLatency.add(listRes.timings.duration);
  const listOk = check(listRes, {
    'list games 200': (r) => r.status === 200,
    'list games has items': (r) => {
      try {
        return Array.isArray(r.json('items'));
      } catch (_) {
        return false;
      }
    },
  });
  catalogErrorRate.add(!listOk);

  const slug = SLUGS[Math.floor(Math.random() * SLUGS.length)];
  const detailRes = http.get(`${BASE_URL}/api/v1/games/${slug}`, {
    tags: { endpoint: 'get_game_by_slug' },
  });
  catalogSlugLatency.add(detailRes.timings.duration);
  const detailOk = check(detailRes, {
    'get game 200': (r) => r.status === 200,
    'get game matches slug': (r) => {
      try {
        return r.json('slug') === slug;
      } catch (_) {
        return false;
      }
    },
  });
  catalogErrorRate.add(!detailOk);

  sleep(0.1);
}
