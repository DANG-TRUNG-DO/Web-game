import { useEffect, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { apiClient } from '../api/client';
import { RefreshIcon, TrophyIcon } from '../components/Icons';

export function LeaderboardPage() {
  const [selectedSlug, setSelectedSlug] = useState<string>('card-war');

  const gamesQuery = useQuery({
    queryKey: ['games-for-leaderboard'],
    queryFn: () => apiClient.listGames({ limit: 20 }),
  });

  useEffect(() => {
    const items = gamesQuery.data?.items;
    if (items && items.length > 0 && !items.some((g) => g.slug === selectedSlug)) {
      setSelectedSlug(items[0].slug);
    }
  }, [gamesQuery.data, selectedSlug]);

  const leaderboardQuery = useQuery({
    queryKey: ['leaderboard', selectedSlug],
    queryFn: () => apiClient.getLeaderboard(selectedSlug, 25),
    enabled: Boolean(selectedSlug),
  });

  const games = gamesQuery.data?.items ?? [];
  const entries = leaderboardQuery.data?.entries ?? [];

  return (
    <div className="page-container narrow">
      <div className="section-header">
        <div>
          <span className="eyebrow">
            <TrophyIcon width={14} height={14} />
            <span>Event-Driven Rankings</span>
          </span>
          <h1>Global Leaderboard</h1>
        </div>
        <button
          type="button"
          className="btn btn-secondary"
          onClick={() => void leaderboardQuery.refetch()}
          disabled={leaderboardQuery.isFetching}
        >
          <RefreshIcon width={16} height={16} />
          <span>{leaderboardQuery.isFetching ? 'Refreshing...' : 'Refresh'}</span>
        </button>
      </div>

      {games.length > 0 && (
        <div className="genre-chips" style={{ marginBottom: 20 }}>
          {games.map((g) => (
            <button
              key={g.slug}
              type="button"
              className={`chip ${selectedSlug === g.slug ? 'chip-active' : ''}`}
              onClick={() => setSelectedSlug(g.slug)}
            >
              {g.title}
            </button>
          ))}
        </div>
      )}

      {leaderboardQuery.isError && (
        <div className="card error-box" role="alert">
          <strong>Could not load leaderboard:</strong>{' '}
          {leaderboardQuery.error instanceof Error
            ? leaderboardQuery.error.message
            : 'Failed to load leaderboard'}
        </div>
      )}

      {!leaderboardQuery.isError && (
        <div className="card">
          {leaderboardQuery.isLoading && <p className="muted-text">Loading rankings...</p>}

          {!leaderboardQuery.isLoading && entries.length === 0 && (
            <div className="center-box">
              <h3>No Ranked Matches Yet</h3>
              <p className="muted-text">
                Complete a match in <code>{selectedSlug}</code> to claim the #1 spot on the Arcadia
                leaderboard.
              </p>
            </div>
          )}

        {entries.length > 0 && (
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th>Rank</th>
                  <th>Player</th>
                  <th>Matches</th>
                  <th>Wins</th>
                  <th style={{ textAlign: 'right' }}>Total Score</th>
                </tr>
              </thead>
              <tbody>
                {entries.map((entry) => (
                  <tr key={entry.playerId}>
                    <td>
                      <span className={`rank-badge rank-${entry.rank <= 3 ? entry.rank : 'other'}`}>
                        #{entry.rank}
                      </span>
                    </td>
                    <td>
                      <div className="player-cell">
                        <span className="avatar-dot">
                          {entry.displayName.slice(0, 1).toUpperCase()}
                        </span>
                        <strong>{entry.displayName}</strong>
                      </div>
                    </td>
                    <td>{entry.matchesPlayed}</td>
                    <td>
                      {entry.wins}{' '}
                      {entry.matchesPlayed > 0 && (
                        <span className="muted-text">
                          ({Math.round((entry.wins / entry.matchesPlayed) * 100)}%)
                        </span>
                      )}
                    </td>
                    <td style={{ textAlign: 'right' }}>
                      <strong className="score-highlight">
                        {entry.totalScore.toLocaleString()}
                      </strong>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        </div>
      )}
    </div>
  );
}
