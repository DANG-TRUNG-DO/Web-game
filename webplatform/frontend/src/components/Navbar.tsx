import { useEffect, useRef, useState } from 'react';
import { Link, NavLink } from 'react-router-dom';
import { useAuth } from '../auth/AuthContext';
import {
  ChevronDownIcon,
  GamepadIcon,
  LogOutIcon,
  SettingsIcon,
  ShieldIcon,
  TrophyIcon,
  UserIcon,
} from './Icons';

export function Navbar() {
  const { isAuthenticated, isAdmin, profile, user, isLoading, login, logout } = useAuth();
  const [menuOpen, setMenuOpen] = useState(false);
  const dropdownRef = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    if (!menuOpen) return;
    const handleClickOutside = (event: MouseEvent) => {
      if (dropdownRef.current && !dropdownRef.current.contains(event.target as Node)) {
        setMenuOpen(false);
      }
    };
    const handleEscape = (event: KeyboardEvent) => {
      if (event.key === 'Escape') {
        setMenuOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    document.addEventListener('keydown', handleEscape);
    return () => {
      document.removeEventListener('mousedown', handleClickOutside);
      document.removeEventListener('keydown', handleEscape);
    };
  }, [menuOpen]);

  const displayName =
    profile?.displayName ||
    user?.profile?.preferred_username ||
    user?.profile?.email ||
    'Player';

  return (
    <header className="navbar">
      <div className="navbar-inner">
        <Link to="/" className="brand" aria-label="Arcadia Home">
          <span className="brand-mark">
            <GamepadIcon width={22} height={22} />
          </span>
          <span className="brand-text">ARCADIA</span>
        </Link>

        <nav className="nav-links" aria-label="Main navigation">
          <NavLink to="/" end className={({ isActive }) => (isActive ? 'nav-link active' : 'nav-link')}>
            <GamepadIcon width={17} height={17} />
            <span>Games</span>
          </NavLink>
          <NavLink
            to="/leaderboard"
            className={({ isActive }) => (isActive ? 'nav-link active' : 'nav-link')}
          >
            <TrophyIcon width={17} height={17} />
            <span>Leaderboard</span>
          </NavLink>
          {isAdmin && (
            <NavLink
              to="/admin/games"
              className={({ isActive }) => (isActive ? 'nav-link active' : 'nav-link')}
            >
              <ShieldIcon width={17} height={17} />
              <span>Admin</span>
            </NavLink>
          )}
        </nav>

        <div className="nav-actions">
          {isLoading ? (
            <span className="muted-text">Checking session...</span>
          ) : isAuthenticated ? (
            <div className="dropdown" ref={dropdownRef}>
              <button
                type="button"
                className="profile-trigger"
                aria-haspopup="menu"
                aria-expanded={menuOpen}
                onClick={() => setMenuOpen((o) => !o)}
              >
                <span className="avatar-dot">{displayName.slice(0, 1).toUpperCase()}</span>
                <span>{displayName}</span>
                {isAdmin && <span className="role-pill">ADMIN</span>}
                <ChevronDownIcon width={15} height={15} />
              </button>
              {menuOpen && (
                <div className="dropdown-menu" role="menu">
                  <Link
                    to="/profile"
                    role="menuitem"
                    className="dropdown-item"
                    onClick={() => setMenuOpen(false)}
                  >
                    <UserIcon width={16} height={16} />
                    <span>My Profile</span>
                  </Link>
                  {isAdmin && (
                    <Link
                      to="/admin/games"
                      role="menuitem"
                      className="dropdown-item"
                      onClick={() => setMenuOpen(false)}
                    >
                      <SettingsIcon width={16} height={16} />
                      <span>Manage Games</span>
                    </Link>
                  )}
                  <button
                    type="button"
                    role="menuitem"
                    className="dropdown-item danger"
                    onClick={() => {
                      setMenuOpen(false);
                      void logout();
                    }}
                  >
                    <LogOutIcon width={16} height={16} />
                    <span>Sign Out</span>
                  </button>
                </div>
              )}
            </div>
          ) : (
            <button type="button" className="btn btn-primary" onClick={() => void login()}>
              <UserIcon width={17} height={17} />
              <span>Sign In</span>
            </button>
          )}
        </div>
      </div>
    </header>
  );
}
