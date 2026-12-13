-- V2: Seed initial games for local development
-- Dev service API keys (SHA-256 hex):
--   mock-game -> "mock-game-dev-api-key"
--   card-war  -> "card-war-dev-api-key"

INSERT INTO games (
    id, slug, title, summary, description, genre, cover_url,
    game_url, allowed_origin, status, service_api_key_hash, created_at, updated_at
) VALUES
(
    '11111111-1111-4111-8111-111111111101',
    'card-war',
    'Card War: Cartoon Clash',
    'Tactical 2D cartoon card battler with 3v3 creature arenas and combo decks.',
    'Build a custom squad of 3 cartoon creatures and a 15-card tactical deck. Manage Energy each turn, trigger shields, burns, and chain combos to defeat AI bosses and climb the Arcadia leaderboard.',
    'Strategy',
    'https://images.unsplash.com/photo-1614680376573-df3480f0c6ff?auto=format&fit=crop&w=1200&q=80',
    'http://localhost:3001',
    'http://localhost:3001',
    'PUBLISHED',
    '8c26d462f00f90aa564fb36785c19be2481c72b55a0e80798858cd2bd6b24da4',
    NOW() - INTERVAL '2 days',
    NOW() - INTERVAL '2 days'
),
(
    '11111111-1111-4111-8111-111111111102',
    'mock-game',
    'Arcadia Mock Game Harness',
    'Interactive postMessage v1.0 protocol verifier for Track A development.',
    'Standalone HTML5 test harness running on localhost:3099. Validates cross-origin iframe handshake (GAME_READY -> LAUNCH_TICKET -> SESSION_ESTABLISHED / SESSION_ERROR) without requiring Card War to be built.',
    'Arcade',
    'https://images.unsplash.com/photo-1550745165-9bc0b252726f?auto=format&fit=crop&w=1200&q=80',
    'http://localhost:3099',
    'http://localhost:3099',
    'PUBLISHED',
    'f0858c1e34423e9669aae0efc1f5385abe931f9cf7872d2279d380da6804ef22',
    NOW() - INTERVAL '1 day',
    NOW() - INTERVAL '1 day'
);
