import { useState } from 'react';
import { Link, NavLink } from 'react-router-dom';
import { useAuth } from '../auth/AuthContext';

export function Navbar() {
  const { isAuthenticated, isAdmin, profile, user, isLoading, login, logout } = useAuth();
  const [menuOpen, setMenuOpen] = useState(false);

  const displayName =
    profile?.displayName ||
    user?.profile?.preferred_username ||
    user?.profile?.email ||
    'Player';

  return (
    <header className="navbar">
      <div className="navbar-inner">
        <Link to="/" className="brand">
          <span className="brand-mark">A</span>
          <span>ARCADIA</span>
        </Link>

        <nav className="nav-links">
          <NavLink to="/" end className={({ isActive }) => (isActive ? 'nav-link active' : 'nav-link')}>
            Games
          </NavLink>
          <NavLink
            to="/leaderboard"
            className={({ isActive }) => (isActive ? 'nav-link active' : 'nav-link')}
          >
            Leaderboard
          </NavLink>
          {isAdmin && (
            <NavLink
              to="/admin/games"
              className={({ isActive }) => (isActive ? 'nav-link active' : 'nav-link')}
            >
              Admin
            </NavLink>
          )}
        </nav>

        <div className="nav-actions">
          {isLoading ? (
            <span className="muted-text">Checking session...</span>
          ) : isAuthenticated ? (
            <div className="dropdown">
              <button
                type="button"
                className="profile-trigger"
                onClick={() => setMenuOpen((o) => !o)}
              >
                <span className="avatar-dot">{displayName.slice(0, 1).toUpperCase()}</span>
                <span>{displayName}</span>
                {isAdmin && <span className="role-pill">ADMIN</span>}
              </button>
              {menuOpen && (
                <div className="dropdown-menu" onMouseLeave={() => setMenuOpen(false)}>
                  <Link to="/profile" className="dropdown-item" onClick={() => setMenuOpen(false)}>
                    My Profile
                  </Link>
                  {isAdmin && (
                    <Link
                      to="/admin/games"
                      className="dropdown-item"
                      onClick={() => setMenuOpen(false)}
                    >
                      Manage Games
                    </Link>
                  )}
                  <button
                    type="button"
                    className="dropdown-item danger"
                    onClick={() => {
                      setMenuOpen(false);
                      void logout();
                    }}
                  >
                    Sign Out
                  </button>
                </div>
              )}
            </div>
          ) : (
            <button type="button" className="btn btn-primary" onClick={() => void login()}>
              Sign In
            </button>
          )}
        </div>
      </div>
    </header>
  );
}
