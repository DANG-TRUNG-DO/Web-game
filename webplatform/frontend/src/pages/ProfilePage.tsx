import { useEffect, useState, type FormEvent } from 'react';
import { useMutation } from '@tanstack/react-query';
import { apiClient } from '../api/client';
import { useAuth } from '../auth/AuthContext';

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

  return (
    <div className="page-container narrow">
      <h1>My Profile</h1>

      <div className="card profile-card">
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
    </div>
  );
}
