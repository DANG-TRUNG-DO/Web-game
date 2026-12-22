import { useState } from 'react';
import { Link } from 'react-router-dom';
import { useInfiniteQuery } from '@tanstack/react-query';
import { apiClient } from '../api/client';
import {
  GamepadIcon,
  PlayIcon,
  SearchIcon,
  ShieldIcon,
  SparklesIcon,
  TrophyIcon,
  ZapIcon,
  genreThemeClass,
} from '../components/Icons';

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
          <span className="eyebrow">
            <SparklesIcon width={14} height={14} />
            <span>Multi-Game Browser Portal</span>
          </span>
          <h1>Play Colorful Web Games with One Identity</h1>
          <p>
            Discover curated indie browser games powered by secure cross-origin launch tickets —
            zero downloads, instant play, unified Arcadia profile.
          </p>
          <div className="hero-highlights">
            <span className="highlight-pill sky">
              <ZapIcon width={14} height={14} />
              <span>Instant Play</span>
            </span>
            <span className="highlight-pill violet">
              <ShieldIcon width={14} height={14} />
              <span>Single Sign-On</span>
            </span>
            <span className="highlight-pill mint">
              <TrophyIcon width={14} height={14} />
              <span>Live Leaderboards</span>
            </span>
          </div>
        </div>

        <div className="hero-art" aria-hidden="true">
          <div className="hero-art-card left">
            <ZapIcon width={42} height={42} />
          </div>
          <div className="hero-art-card center">
            <GamepadIcon width={48} height={48} />
          </div>
          <div className="hero-art-card right">
            <TrophyIcon width={42} height={42} />
          </div>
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
          <div className="search-input-wrap">
            <SearchIcon className="search-icon" width={18} height={18} />
            <input
              type="search"
              value={searchInput}
              onChange={(e) => setSearchInput(e.target.value)}
              placeholder="Search games..."
              aria-label="Search games"
              className="input"
            />
          </div>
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

        <div className="genre-chips" role="group" aria-label="Filter by genre">
          {GENRES.map((item) => {
            const themeClass = item === 'All' ? '' : genreThemeClass(item);
            return (
              <button
                key={item}
                type="button"
                aria-pressed={genre === item}
                className={`chip ${genre === item ? `chip-active ${themeClass}` : ''}`}
                onClick={() => setGenre(item)}
              >
                {item}
              </button>
            );
          })}
        </div>
      </section>

      {gamesQuery.isLoading && <div className="card center-box">Loading game library...</div>}

      {gamesQuery.isError && (
        <div className="card error-box" role="alert">
          <strong>Could not load games:</strong>{' '}
          {gamesQuery.error instanceof Error ? gamesQuery.error.message : 'Unknown error'}
        </div>
      )}

      {!gamesQuery.isLoading && !gamesQuery.isError && games.length === 0 && (
        <div className="card center-box">
          <h3>No matching games found</h3>
          <p className="muted-text">Try clearing your search or choosing another genre.</p>
        </div>
      )}

      <section className="game-grid">
        {games.map((game) => {
          const themeClass = genreThemeClass(game.genre);
          return (
            <article key={game.id} className="game-card">
              <div
                className={`game-cover ${themeClass}`}
                style={game.coverUrl ? { backgroundImage: `url(${game.coverUrl})` } : undefined}
              >
                {!game.coverUrl && (
                  <div className="cover-emblem" aria-hidden="true">
                    <GamepadIcon width={36} height={36} />
                  </div>
                )}
                <span className={`genre-badge ${themeClass}`}>{game.genre}</span>
              </div>
              <div className="game-body">
                <h3>{game.title}</h3>
                <p className="game-summary">{game.summary}</p>
                <div className="game-actions">
                  <Link to={`/games/${game.slug}`} className="btn btn-secondary">
                    Details
                  </Link>
                  <Link to={`/play/${game.slug}`} className="btn btn-play">
                    <PlayIcon width={14} height={14} />
                    <span>Play Now</span>
                  </Link>
                </div>
              </div>
            </article>
          );
        })}
      </section>

      {gamesQuery.hasNextPage && (
        <div className="load-more-row">
          <button
            type="button"
            className="btn btn-secondary btn-lg"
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
