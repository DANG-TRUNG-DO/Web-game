import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react';
import type { User } from 'oidc-client-ts';
import { apiClient } from '../api/client';
import type { PlayerProfileResponse } from '../api/types';
import { extractRolesFromAccessToken, userManager } from './oidcConfig';

interface AuthContextValue {
  user: User | null;
  profile: PlayerProfileResponse | null;
  isLoading: boolean;
  isAuthenticated: boolean;
  isAdmin: boolean;
  accessToken: string | null;
  login: (returnTo?: string) => Promise<void>;
  logout: () => Promise<void>;
  refreshProfile: () => Promise<void>;
}

const AuthContext = createContext<AuthContextValue | null>(null);

export function AuthProvider({ children }: { children: ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [profile, setProfile] = useState<PlayerProfileResponse | null>(null);
  const [isLoading, setIsLoading] = useState(true);

  const loadProfile = useCallback(async (currentUser: User | null) => {
    if (!currentUser || currentUser.expired || !currentUser.access_token) {
      setProfile(null);
      return;
    }
    try {
      const me = await apiClient.getMyProfile(currentUser.access_token);
      setProfile(me);
    } catch {
      // Backend might be offline during isolated UI testing; keep OIDC user session active.
      setProfile(null);
    }
  }, []);

  useEffect(() => {
    let active = true;
    userManager
      .getUser()
      .then(async (loaded) => {
        if (!active) return;
        const validUser = loaded && !loaded.expired ? loaded : null;
        setUser(validUser);
        await loadProfile(validUser);
      })
      .finally(() => {
        if (active) setIsLoading(false);
      });

    const onUserLoaded = (loaded: User) => {
      setUser(loaded);
      void loadProfile(loaded);
    };
    const onUserUnloaded = () => {
      setUser(null);
      setProfile(null);
    };

    userManager.events.addUserLoaded(onUserLoaded);
    userManager.events.addUserUnloaded(onUserUnloaded);
    return () => {
      active = false;
      userManager.events.removeUserLoaded(onUserLoaded);
      userManager.events.removeUserUnloaded(onUserUnloaded);
    };
  }, [loadProfile]);

  const login = useCallback(async (returnTo?: string) => {
    const target = returnTo || window.location.pathname + window.location.search;
    await userManager.signinRedirect({ state: { returnTo: target } });
  }, []);

  const logout = useCallback(async () => {
    setProfile(null);
    setUser(null);
    await userManager.signoutRedirect();
  }, []);

  const refreshProfile = useCallback(async () => {
    const current = await userManager.getUser();
    await loadProfile(current && !current.expired ? current : null);
  }, [loadProfile]);

  const value = useMemo<AuthContextValue>(() => {
    const isAuthenticated = Boolean(user && !user.expired && user.access_token);
    const roles = profile?.roles ?? extractRolesFromAccessToken(user?.access_token);
    return {
      user,
      profile,
      isLoading,
      isAuthenticated,
      isAdmin: roles.includes('ADMIN'),
      accessToken: isAuthenticated ? (user?.access_token ?? null) : null,
      login,
      logout,
      refreshProfile,
    };
  }, [user, profile, isLoading, login, logout, refreshProfile]);

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth(): AuthContextValue {
  const ctx = useContext(AuthContext);
  if (!ctx) {
    throw new Error('useAuth must be used inside AuthProvider');
  }
  return ctx;
}
