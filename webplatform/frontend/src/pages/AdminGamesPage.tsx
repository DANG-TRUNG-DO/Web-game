import { useState, type FormEvent } from 'react';
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { apiClient } from '../api/client';
import type { GameResponse, GameStatus, UpsertGameRequest } from '../api/types';
import { useAuth } from '../auth/AuthContext';

const STATUSES: GameStatus[] = ['DRAFT', 'PUBLISHED', 'MAINTENANCE', 'ARCHIVED'];

const EMPTY_FORM: UpsertGameRequest = {
  slug: '',
  title: '',
  summary: '',
  description: '',
  genre: 'Arcade',
  coverUrl: '',
  gameUrl: 'http://localhost:3099',
  allowedOrigin: 'http://localhost:3099',
};

export function AdminGamesPage() {
  const { isAuthenticated, isAdmin, isLoading, accessToken, login } = useAuth();
  const queryClient = useQueryClient();

  const [editingSlug, setEditingSlug] = useState<string | null>(null);
  const [form, setForm] = useState<UpsertGameRequest>(EMPTY_FORM);
  const [feedback, setFeedback] = useState<string | null>(null);

  const gamesQuery = useQuery({
    queryKey: ['admin-games'],
    queryFn: () => apiClient.listAllGamesAdmin(accessToken!),
    enabled: Boolean(isAuthenticated && isAdmin && accessToken),
  });

  const saveMutation = useMutation({
    mutationFn: async () => {
      if (!accessToken) throw new Error('Not authenticated');
      const payload: UpsertGameRequest = {
        ...form,
        slug: form.slug.trim(),
        title: form.title.trim(),
        summary: form.summary.trim(),
        description: form.description.trim(),
        genre: form.genre.trim(),
        coverUrl: form.coverUrl?.trim() ? form.coverUrl.trim() : null,
        gameUrl: form.gameUrl.trim(),
        allowedOrigin: form.allowedOrigin.trim(),
      };
      if (editingSlug) {
        return apiClient.updateGameAdmin(accessToken, editingSlug, payload);
      }
      return apiClient.createGameAdmin(accessToken, payload);
    },
    onSuccess: (saved) => {
      setFeedback(editingSlug ? `Updated "${saved.title}"` : `Created "${saved.title}" (DRAFT)`);
      setEditingSlug(null);
      setForm(EMPTY_FORM);
      void queryClient.invalidateQueries({ queryKey: ['admin-games'] });
      void queryClient.invalidateQueries({ queryKey: ['games'] });
    },
  });

  const statusMutation = useMutation({
    mutationFn: ({ slug, status }: { slug: string; status: GameStatus }) =>
      apiClient.updateGameStatusAdmin(accessToken!, slug, status),
    onSuccess: (updated) => {
      setFeedback(`Status of "${updated.slug}" changed to ${updated.status}`);
      void queryClient.invalidateQueries({ queryKey: ['admin-games'] });
      void queryClient.invalidateQueries({ queryKey: ['games'] });
    },
  });

  if (isLoading) {
    return (
      <div className="page-container">
        <div className="card center-box">Loading...</div>
      </div>
    );
  }

  if (!isAuthenticated) {
    return (
      <div className="page-container">
        <div className="card center-box">
          <h2>Admin Access Required</h2>
          <button type="button" className="btn btn-primary" onClick={() => void login('/admin/games')}>
            Sign In as Admin
          </button>
        </div>
      </div>
    );
  }

  if (!isAdmin) {
    return (
      <div className="page-container">
        <div className="card error-box">
          <h2>403 — Forbidden</h2>
          <p>Your account does not have the ADMIN role required to manage the game catalog.</p>
        </div>
      </div>
    );
  }

  const startEdit = (game: GameResponse) => {
    setEditingSlug(game.slug);
    setForm({
      slug: game.slug,
      title: game.title,
      summary: game.summary,
      description: game.description,
      genre: game.genre,
      coverUrl: game.coverUrl ?? '',
      gameUrl: game.gameUrl,
      allowedOrigin: game.allowedOrigin,
    });
    setFeedback(null);
  };

  const handleSubmit = (e: FormEvent) => {
    e.preventDefault();
    setFeedback(null);
    saveMutation.mutate();
  };

  return (
    <div className="page-container">
      <h1 className="page-title">Admin — Game Catalog</h1>

      <div className="admin-layout">
        <div className="card">
          <h2>{editingSlug ? `Edit Game: ${editingSlug}` : 'Register New Game'}</h2>
          <form className="form-stack" onSubmit={handleSubmit}>
            <label className="field">
              <span>Slug (lowercase, digits, hyphens)</span>
              <input
                className="input"
                value={form.slug}
                disabled={Boolean(editingSlug)}
                onChange={(e) => setForm((f) => ({ ...f, slug: e.target.value }))}
                pattern="^[a-z0-9-]+$"
                required
              />
            </label>
            <label className="field">
              <span>Title</span>
              <input
                className="input"
                value={form.title}
                onChange={(e) => setForm((f) => ({ ...f, title: e.target.value }))}
                required
              />
            </label>
            <label className="field">
              <span>Genre</span>
              <input
                className="input"
                value={form.genre}
                onChange={(e) => setForm((f) => ({ ...f, genre: e.target.value }))}
                required
              />
            </label>
            <label className="field">
              <span>Summary</span>
              <input
                className="input"
                value={form.summary}
                onChange={(e) => setForm((f) => ({ ...f, summary: e.target.value }))}
                required
              />
            </label>
            <label className="field">
              <span>Description</span>
              <textarea
                className="input textarea"
                rows={3}
                value={form.description}
                onChange={(e) => setForm((f) => ({ ...f, description: e.target.value }))}
                required
              />
            </label>
            <label className="field">
              <span>Game URL</span>
              <input
                className="input"
                type="url"
                value={form.gameUrl}
                onChange={(e) => setForm((f) => ({ ...f, gameUrl: e.target.value }))}
                required
              />
            </label>
            <label className="field">
              <span>Allowed Origin</span>
              <input
                className="input"
                type="url"
                value={form.allowedOrigin}
                onChange={(e) => setForm((f) => ({ ...f, allowedOrigin: e.target.value }))}
                required
              />
            </label>
            <label className="field">
              <span>Cover URL (optional)</span>
              <input
                className="input"
                type="url"
                value={form.coverUrl ?? ''}
                onChange={(e) => setForm((f) => ({ ...f, coverUrl: e.target.value }))}
              />
            </label>

            {saveMutation.isError && (
              <div className="error-box">
                {saveMutation.error instanceof Error ? saveMutation.error.message : 'Save failed'}
              </div>
            )}
            {feedback && <div className="success-box">{feedback}</div>}

            <div className="form-actions">
              <button type="submit" className="btn btn-primary" disabled={saveMutation.isPending}>
                {saveMutation.isPending
                  ? 'Saving...'
                  : editingSlug
                    ? 'Update Game'
                    : 'Create Game'}
              </button>
              {editingSlug && (
                <button
                  type="button"
                  className="btn btn-ghost"
                  onClick={() => {
                    setEditingSlug(null);
                    setForm(EMPTY_FORM);
                  }}
                >
                  Cancel
                </button>
              )}
            </div>
          </form>
        </div>

        <div className="card">
          <h2>Catalog Entries ({gamesQuery.data?.length ?? 0})</h2>
          {gamesQuery.isLoading && <p>Loading games...</p>}
          <div className="admin-list">
            {(gamesQuery.data ?? []).map((game) => (
              <div key={game.id} className="admin-row">
                <div>
                  <strong>{game.title}</strong>{' '}
                  <code className="muted-text">/{game.slug}</code>
                  <div className="muted-text">
                    {game.genre} &middot; {game.gameUrl}
                  </div>
                </div>
                <div className="admin-row-actions">
                  <select
                    className="select"
                    value={game.status}
                    onChange={(e) =>
                      statusMutation.mutate({
                        slug: game.slug,
                        status: e.target.value as GameStatus,
                      })
                    }
                  >
                    {STATUSES.map((st) => (
                      <option key={st} value={st}>
                        {st}
                      </option>
                    ))}
                  </select>
                  <button
                    type="button"
                    className="btn btn-secondary"
                    onClick={() => startEdit(game)}
                  >
                    Edit
                  </button>
                </div>
              </div>
            ))}
          </div>
        </div>
      </div>
    </div>
  );
}
