import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { userManager } from '../auth/oidcConfig';

export function AuthCallbackPage() {
  const navigate = useNavigate();
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    userManager
      .signinRedirectCallback()
      .then((user) => {
        const state = user.state as { returnTo?: string } | undefined;
        const target = state?.returnTo && state.returnTo.startsWith('/') ? state.returnTo : '/';
        navigate(target, { replace: true });
      })
      .catch((err: unknown) => {
        const msg = err instanceof Error ? err.message : 'OIDC login callback failed';
        setError(msg);
      });
  }, [navigate]);

  if (error) {
    return (
      <div className="page-container">
        <div className="card error-box">
          <h2>Authentication Failed</h2>
          <p>{error}</p>
          <button type="button" className="btn btn-primary" onClick={() => navigate('/')}>
            Return Home
          </button>
        </div>
      </div>
    );
  }

  return (
    <div className="page-container">
      <div className="card center-box">
        <p>Completing secure sign-in with Keycloak...</p>
      </div>
    </div>
  );
}
