import { Link, useNavigate, useParams } from 'react-router-dom';
import { useQuery } from '@tanstack/react-query';
import { apiClient } from '../api/client';
import { useAuth } from '../auth/AuthContext';

export function GameDetailPage() {
  const { slug = '' } = useParams();
  const navigate = useNavigate();
  const { isAuthenticated, login } = useAuth();

  const gameQuery = useQuery({
    queryKey: ['game', slug],
    queryFn: () => apiClient.getGameBySlug(slug),
    enabled: Boolean(slug),
  });

  if (gameQuery.isLoading) {
    return (
      <div className="page-container">
        <div className="card center-box">Loading game details...</div>
      </div>
    );
  }

  if (gameQuery.isError || !gameQuery.data) {
    return (
      <div className="page-container">
        <div className="card error-box">
          <h2>Game Not Found</h2>
          <p>{gameQuery.error instanceof Error ? gameQuery.error.message : 'Unable to load game.'}</p>
          <Link to="/" className="btn btn-secondary">
            Back to Library
          </Link>
        </div>
      </div>
    );
  }

  const game = gameQuery.data;

  const handlePlay = () => {
    if (!isAuthenticated) {
      void login(`/play/${game.slug}`);
      return;
    }
    navigate(`/play/${game.slug}`);
  };

  return (
    <div className="page-container">
      <Link to="/" className="back-link">
        &larr; Back to Game Library
      </Link>

      <div className="detail-card">
        <div
          className="detail-banner"
          style={game.coverUrl ? { backgroundImage: `url(${game.coverUrl})` } : undefined}
        >
          <div className="detail-banner-overlay">
            <span className="genre-badge">{game.genre}</span>
            <span className={`status-pill status-${game.status.toLowerCase()}`}>{game.status}</span>
          </div>
        </div>

        <div className="detail-content">
          <div className="detail-header">
            <div>
              <h1>{game.title}</h1>
              <p className="detail-summary">{game.summary}</p>
            </div>
            <button
              type="button"
              className="btn btn-primary btn-lg"
              disabled={game.status !== 'PUBLISHED'}
              onClick={handlePlay}
            >
              {game.status === 'PUBLISHED'
                ? isAuthenticated
                  ? 'Play Now'
                  : 'Sign In to Play'
                : 'Unavailable'}
            </button>
          </div>

          <div className="detail-description">
            <h3>About This Game</h3>
            <p>{game.description}</p>
          </div>

          <div className="detail-meta">
            <div>
              <span className="meta-label">Slug</span>
              <code>{game.slug}</code>
            </div>
            <div>
              <span className="meta-label">Game Origin</span>
              <code>{game.allowedOrigin}</code>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
