export type GameStatus = 'DRAFT' | 'PUBLISHED' | 'MAINTENANCE' | 'ARCHIVED';

export interface PlayerProfileResponse {
  playerId: string;
  displayName: string;
  avatarUrl: string | null;
  bio: string | null;
  roles: string[];
}

export interface UpdateProfileRequest {
  displayName: string;
  avatarUrl: string | null;
  bio: string | null;
}

export interface GameResponse {
  id: string;
  slug: string;
  title: string;
  summary: string;
  description: string;
  genre: string;
  coverUrl: string | null;
  gameUrl: string;
  allowedOrigin: string;
  status: GameStatus;
  serviceApiKey?: string;
}

export interface RotateApiKeyResponse {
  slug: string;
  serviceApiKey: string;
  rotatedAt: string;
}

export interface GameListResponse {
  items: GameResponse[];
  nextCursor: string | null;
  hasMore: boolean;
}

export interface UpsertGameRequest {
  slug: string;
  title: string;
  summary: string;
  description: string;
  genre: string;
  coverUrl: string | null;
  gameUrl: string;
  allowedOrigin: string;
}

export interface LaunchGameResponse {
  launchId: string;
  ticket: string;
  gameUrl: string;
  gameOrigin: string;
  expiresAt: string;
}

export interface LeaderboardEntryResponse {
  rank: number;
  playerId: string;
  displayName: string;
  avatarUrl: string | null;
  totalScore: number;
  matchesPlayed: number;
  wins: number;
}

export interface LeaderboardResponse {
  gameSlug: string;
  entries: LeaderboardEntryResponse[];
}

export interface PlayerActivityItemResponse {
  id: string;
  matchId: string;
  gameSlug: string;
  result: string;
  score: number;
  expGained: number;
  occurredAt: string;
}

export interface PlayerActivityListResponse {
  items: PlayerActivityItemResponse[];
}

export interface ProblemDetail {
  type?: string;
  title?: string;
  status?: number;
  detail?: string;
  instance?: string;
  correlationId?: string;
  errors?: Record<string, string>;
}
