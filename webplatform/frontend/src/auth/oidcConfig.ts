import { UserManager, WebStorageStateStore, type UserManagerSettings } from 'oidc-client-ts';

const authority =
  import.meta.env.VITE_KEYCLOAK_AUTHORITY?.toString() || 'http://localhost:8180/realms/arcadia';
const clientId = import.meta.env.VITE_KEYCLOAK_CLIENT_ID?.toString() || 'arcadia-web';
const origin = window.location.origin;

const settings: UserManagerSettings = {
  authority,
  client_id: clientId,
  redirect_uri: `${origin}/auth/callback`,
  post_logout_redirect_uri: `${origin}/`,
  response_type: 'code',
  scope: 'openid profile email',
  automaticSilentRenew: true,
  userStore: new WebStorageStateStore({ store: window.sessionStorage }),
};

export const userManager = new UserManager(settings);

export function extractRolesFromAccessToken(accessToken?: string): string[] {
  if (!accessToken) return [];
  try {
    const payloadSegment = accessToken.split('.')[1];
    if (!payloadSegment) return [];
    const base64 = payloadSegment.replace(/-/g, '+').replace(/_/g, '/');
    const json = atob(base64);
    const parsed = JSON.parse(json) as { realm_access?: { roles?: string[] } };
    const roles = parsed.realm_access?.roles ?? [];
    return roles.map((r) => r.toUpperCase());
  } catch {
    return [];
  }
}
