import { useState } from 'react';
import { Link } from 'react-router-dom';
import { useInfiniteQuery } from '@tanstack/react-query';
import { apiClient } from '../api/client';

const GENRES = ['All', 'Strategy', 'Arcade', 'Action', 'Puzzle'];

export function HomePage() {
  const [genre, setGenre] = useState<string>('All');
  const [searchInput, setSearchInput] = useState('');
  const [submittedQuery, setSubmittedQuery] = useState('');

  const gamesQuery = useInfiniteQuery({
    queryKey: ['games', genre, submittedQuery],
    queryFn: ({ pageParam }) =>
      apiClient.listGames({
        genre: genre === 'All' ? undefined : genre,
        q: submittedQuery || undefined,
        cursor: pageParam,
        limit: 12,
      }),
    initialPageParam: undefined as string | undefined,
    getNextPageParam: (lastPage) => (lastPage.hasMore ? (lastPage.nextCursor ?? undefined) : undefined),
  });

  const games = gamesQuery.data?.pages.flatMap((p) => p.items) ?? [];

  return (
    <div className="page-container">
      <section className="hero">
        <div className="hero-content">
          <span className="eyebrow">MULTI-GAME BROWSER PORTAL</span>
          <h1>Play Independent Web Games with One Identity</h1>
          <p>
            Discover curated browser games powered by secure cross-origin launch tickets — zero
            downloads, instant play, unified Arcadia profile.
          </p>
        </div>
      </section>

      <section className="toolbar">
        <form
          className="search-form"
          onSubmit={(e) => {
            e.preventDefault();
            setSubmittedQuery(searchInput.trim());
          }}
        >
          <input
            type="search"
            value={searchInput}
            onChange={(e) => setSearchInput(e.target.value)}
            placeholder="Search games by title or description..."
            className="input"
          />
          <button type="submit" className="btn btn-primary">
            Search
          </button>
          {submittedQuery && (
            <button
              type="button"
              className="btn btn-ghost"
              onClick={() => {
                setSearchInput('');
                setSubmittedQuery('');
              }}
            >
              Clear
            </button>
          )}
        </form>

        <div className="genre-chips">
          {GENRES.map((item) => (
            <button
              key={item}
              type="button"
              className={`chip ${genre === item ? 'chip-active' : ''}`}
              onClick={() => setGenre(item)}
            >
              {item}
            </button>
          ))}
        </div>
      </section>

      {gamesQuery.isLoading && <div className="card center-box">Loading game library...</div>}

      {gamesQuery.isError && (
        <div className="card error-box">
          <strong>Could not load games:</strong>{' '}
          {gamesQuery.error instanceof Error ? gamesQuery.error.message : 'Unknown error'}
        </div>
      )}

      {!gamesQuery.isLoading && !gamesQuery.isError && games.length === 0 && (
        <div className="card center-box">No published games match your filter.</div>
      )}

      <section className="game-grid">
        {games.map((game) => (
          <article key={game.id} className="game-card">
            <div
              className="game-cover"
              style={
                game.coverUrl
                  ? { backgroundImage: `url(${game.coverUrl})` }
                  : undefined
              }
            >
              <span className="genre-badge">{game.genre}</span>
            </div>
            <div className="game-body">
              <h3>{game.title}</h3>
              <p className="game-summary">{game.summary}</p>
              <div className="game-actions">
                <Link to={`/games/${game.slug}`} className="btn btn-secondary">
                  Details
                </Link>
                <Link to={`/play/${game.slug}`} className="btn btn-primary">
                  Play Now
                </Link>
              </div>
            </div>
          </article>
        ))}
      </section>

      {gamesQuery.hasNextPage && (
        <div className="load-more-row">
          <button
            type="button"
            className="btn btn-secondary"
            disabled={gamesQuery.isFetchingNextPage}
            onClick={() => void gamesQuery.fetchNextPage()}
          >
            {gamesQuery.isFetchingNextPage ? 'Loading...' : 'Load More Games'}
          </button>
        </div>
      )}
    </div>
  );
}
