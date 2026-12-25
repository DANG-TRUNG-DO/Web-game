import type {
  GameListResponse,
  GameResponse,
  GameStatus,
  LaunchGameResponse,
  LeaderboardResponse,
  PlayerActivityListResponse,
  PlayerProfileResponse,
  ProblemDetail,
  RotateApiKeyResponse,
  UpdateProfileRequest,
  UpsertGameRequest,
} from './types';

export const API_BASE_URL =
  import.meta.env.VITE_API_BASE_URL?.toString() || 'http://localhost:8080';

export class ApiClientError extends Error {
  status: number;
  problem?: ProblemDetail;

  constructor(status: number, message: string, problem?: ProblemDetail) {
    super(message);
    this.name = 'ApiClientError';
    this.status = status;
    this.problem = problem;
  }
}

async function request<T>(
  path: string,
  options: {
    method?: string;
    token?: string | null;
    body?: unknown;
  } = {},
): Promise<T> {
  const headers: Record<string, string> = {
    Accept: 'application/json',
  };
  if (options.token) {
    headers['Authorization'] = `Bearer ${options.token}`;
  }
  if (options.body !== undefined) {
    headers['Content-Type'] = 'application/json';
  }

  const res = await fetch(`${API_BASE_URL}${path}`, {
    method: options.method ?? 'GET',
    headers,
    body: options.body !== undefined ? JSON.stringify(options.body) : undefined,
  });

  if (!res.ok) {
    let problem: ProblemDetail | undefined;
    try {
      problem = (await res.json()) as ProblemDetail;
    } catch {
      // ignore non-JSON error body
    }
    const msg = problem?.detail || problem?.title || `Request failed (${res.status})`;
    throw new ApiClientError(res.status, msg, problem);
  }

  return (await res.json()) as T;
}

export const apiClient = {
  listGames(params: { genre?: string; q?: string; cursor?: string; limit?: number }) {
    const query = new URLSearchParams();
    if (params.genre) query.set('genre', params.genre);
    if (params.q) query.set('q', params.q);
    if (params.cursor) query.set('cursor', params.cursor);
    if (params.limit) query.set('limit', String(params.limit));
    const qs = query.toString();
    return request<GameListResponse>(`/api/v1/games${qs ? `?${qs}` : ''}`);
  },

  getGameBySlug(slug: string) {
    return request<GameResponse>(`/api/v1/games/${encodeURIComponent(slug)}`);
  },

  launchGame(slug: string, token: string) {
    return request<LaunchGameResponse>(`/api/v1/games/${encodeURIComponent(slug)}/launch`, {
      method: 'POST',
      token,
    });
  },

  getMyProfile(token: string) {
    return request<PlayerProfileResponse>('/api/v1/players/me', { token });
  },

  updateMyProfile(token: string, payload: UpdateProfileRequest) {
    return request<PlayerProfileResponse>('/api/v1/players/me', {
      method: 'PUT',
      token,
      body: payload,
    });
  },

  getMyActivity(token: string, limit = 15) {
    return request<PlayerActivityListResponse>(`/api/v1/players/me/activity?limit=${limit}`, {
      token,
    });
  },

  getLeaderboard(slug: string, limit = 25) {
    return request<LeaderboardResponse>(
      `/api/v1/games/${encodeURIComponent(slug)}/leaderboard?limit=${limit}`,
    );
  },

  listAllGamesAdmin(token: string) {
    return request<GameResponse[]>('/api/v1/admin/games', { token });
  },

  createGameAdmin(token: string, payload: UpsertGameRequest) {
    return request<GameResponse>('/api/v1/admin/games', {
      method: 'POST',
      token,
      body: payload,
    });
  },

  updateGameAdmin(token: string, slug: string, payload: UpsertGameRequest) {
    return request<GameResponse>(`/api/v1/admin/games/${encodeURIComponent(slug)}`, {
      method: 'PUT',
      token,
      body: payload,
    });
  },

  updateGameStatusAdmin(token: string, slug: string, status: GameStatus) {
    return request<GameResponse>(`/api/v1/admin/games/${encodeURIComponent(slug)}/status`, {
      method: 'PATCH',
      token,
      body: { status },
    });
  },

  rotateGameApiKeyAdmin(token: string, slug: string) {
    return request<RotateApiKeyResponse>(
      `/api/v1/admin/games/${encodeURIComponent(slug)}/api-key/rotate`,
      {
        method: 'POST',
        token,
      },
    );
  },
};
