import { useEffect, useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { useMutation, useQuery } from '@tanstack/react-query';
import { apiClient } from '../api/client';
import { useAuth } from '../auth/AuthContext';
import { RefreshIcon } from '../components/Icons';

export function ProfilePage() {
  const { isAuthenticated, isLoading, accessToken, profile, login, refreshProfile } = useAuth();
  const [displayName, setDisplayName] = useState('');
  const [avatarUrl, setAvatarUrl] = useState('');
  const [bio, setBio] = useState('');
  const [savedNotice, setSavedNotice] = useState(false);

  useEffect(() => {
    if (profile) {
      setDisplayName(profile.displayName);
      setAvatarUrl(profile.avatarUrl ?? '');
      setBio(profile.bio ?? '');
    }
  }, [profile]);

  const activityQuery = useQuery({
    queryKey: ['my-activity', profile?.playerId],
    queryFn: () => apiClient.getMyActivity(accessToken!, 15),
    enabled: Boolean(isAuthenticated && accessToken),
  });

  const updateMutation = useMutation({
    mutationFn: async () => {
      if (!accessToken) throw new Error('Not authenticated');
      return apiClient.updateMyProfile(accessToken, {
        displayName: displayName.trim(),
        avatarUrl: avatarUrl.trim() || null,
        bio: bio.trim() || null,
      });
    },
    onSuccess: async () => {
      setSavedNotice(true);
      await refreshProfile();
      window.setTimeout(() => setSavedNotice(false), 3000);
    },
  });

  if (isLoading) {
    return (
      <div className="page-container">
        <div className="card center-box">Loading profile...</div>
      </div>
    );
  }

  if (!isAuthenticated) {
    return (
      <div className="page-container">
        <div className="card center-box">
          <h2>My Profile</h2>
          <p>Sign in to view and customize your Arcadia player profile.</p>
          <button type="button" className="btn btn-primary" onClick={() => void login('/profile')}>
            Sign In
          </button>
        </div>
      </div>
    );
  }

  const handleSubmit = (e: FormEvent) => {
    e.preventDefault();
    setSavedNotice(false);
    updateMutation.mutate();
  };

  const activities = activityQuery.data?.items ?? [];

  return (
    <div className="page-container narrow">
      <h1 className="page-title">My Profile</h1>

      <div className="card profile-card" style={{ marginBottom: 24 }}>
        <div className="profile-summary">
          <div className="avatar-large">
            {profile?.avatarUrl ? (
              <img src={profile.avatarUrl} alt={profile.displayName} />
            ) : (
              (displayName || 'P').slice(0, 1).toUpperCase()
            )}
          </div>
          <div>
            <h2>{profile?.displayName || 'Player'}</h2>
            <div className="role-list">
              {(profile?.roles ?? ['PLAYER']).map((role) => (
                <span key={role} className="role-pill">
                  {role}
                </span>
              ))}
            </div>
            {profile?.playerId && (
              <p className="muted-text">
                Player ID: <code>{profile.playerId}</code>
              </p>
            )}
          </div>
        </div>

        <form className="form-stack" onSubmit={handleSubmit}>
          <label className="field">
            <span>Display Name (2–32 chars)</span>
            <input
              className="input"
              value={displayName}
              onChange={(e) => setDisplayName(e.target.value)}
              minLength={2}
              maxLength={32}
              required
            />
          </label>

          <label className="field">
            <span>Avatar URL (optional)</span>
            <input
              className="input"
              type="url"
              value={avatarUrl}
              onChange={(e) => setAvatarUrl(e.target.value)}
              maxLength={500}
              placeholder="https://..."
            />
          </label>

          <label className="field">
            <span>Bio (max 300 chars)</span>
            <textarea
              className="input textarea"
              value={bio}
              onChange={(e) => setBio(e.target.value)}
              maxLength={300}
              rows={3}
              placeholder="Tell other players about your favorite genres..."
            />
          </label>

          {updateMutation.isError && (
            <div className="error-box">
              {updateMutation.error instanceof Error
                ? updateMutation.error.message
                : 'Failed to save profile'}
            </div>
          )}

          {savedNotice && <div className="success-box">Profile updated successfully!</div>}

          <div className="form-actions">
            <button
              type="submit"
              className="btn btn-primary"
              disabled={updateMutation.isPending}
            >
              {updateMutation.isPending ? 'Saving...' : 'Save Changes'}
            </button>
          </div>
        </form>
      </div>

      <div className="card">
        <div className="section-header" style={{ marginBottom: 14 }}>
          <h2 style={{ margin: 0 }}>Recent Match History</h2>
          <button
            type="button"
            className="btn btn-ghost"
            onClick={() => void activityQuery.refetch()}
            disabled={activityQuery.isFetching}
          >
            <RefreshIcon width={15} height={15} />
            <span>{activityQuery.isFetching ? 'Syncing...' : 'Refresh'}</span>
          </button>
        </div>

        {activityQuery.isLoading && <p className="muted-text">Loading match activity...</p>}

        {!activityQuery.isLoading && activities.length === 0 && (
          <p className="muted-text">
            No completed matches recorded yet. Play a game to start building your match history!
          </p>
        )}

        {activities.length > 0 && (
          <div className="activity-list">
            {activities.map((item) => (
              <div key={item.id} className="activity-row">
                <div className="activity-left">
                  <span
                    className={`status-pill ${
                      item.result === 'WIN' ? 'status-published' : 'status-archived'
                    }`}
                  >
                    {item.result}
                  </span>
                  <Link to={`/games/${item.gameSlug}`} className="activity-game">
                    {item.gameSlug}
                  </Link>
                  <span className="muted-text">
                    {new Date(item.occurredAt).toLocaleString()}
                  </span>
                </div>
                <div className="activity-right">
                  <span className="score-highlight">+{item.score} pts</span>
                  <span className="muted-text">+{item.expGained} EXP</span>
                </div>
              </div>
            ))}
          </div>
        )}
      </div>
    </div>
  );
}
