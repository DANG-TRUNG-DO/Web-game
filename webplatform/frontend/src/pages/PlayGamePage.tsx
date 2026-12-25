import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Link, useLocation, useParams, useSearchParams } from 'react-router-dom';
import { useMutation } from '@tanstack/react-query';
import { apiClient } from '../api/client';
import type { LaunchGameResponse } from '../api/types';
import { useAuth } from '../auth/AuthContext';
import { ArrowLeftIcon, MaximizeIcon, RefreshIcon } from '../components/Icons';

const PROTOCOL_VERSION = '1.0';
const HANDSHAKE_TIMEOUT_MS = 15_000;
const ROOM_CODE_PATTERN = /^[A-Z0-9]{4,8}$/;

type HandshakeState =
  | 'REQUESTING_TICKET'
  | 'WAITING_FOR_GAME_READY'
  | 'TICKET_SENT'
  | 'CONNECTED'
  | 'ERROR'
  | 'TIMEOUT';

interface GameEnvelope {
  protocolVersion: string;
  type: 'GAME_READY' | 'LAUNCH_TICKET' | 'SESSION_ESTABLISHED' | 'SESSION_ERROR' | 'GAME_EVENT';
  timestamp: string;
  payload: Record<string, unknown>;
}

export function PlayGamePage() {
  const { slug = '' } = useParams();
  const location = useLocation();
  const [searchParams] = useSearchParams();
  const rawRoom = searchParams.get('room')?.trim().toUpperCase() ?? '';
  const inviteRoom = ROOM_CODE_PATTERN.test(rawRoom) ? rawRoom : null;
  const { isAuthenticated, isLoading: authLoading, accessToken, login } = useAuth();

  const iframeRef = useRef<HTMLIFrameElement | null>(null);
  const stageRef = useRef<HTMLDivElement | null>(null);
  const ticketSentRef = useRef(false);
  const accessTokenRef = useRef<string | null>(accessToken);
  accessTokenRef.current = accessToken;
  const hasAccessToken = Boolean(accessToken);

  const [launchData, setLaunchData] = useState<LaunchGameResponse | null>(null);
  const [handshakeState, setHandshakeState] = useState<HandshakeState>('REQUESTING_TICKET');
  const [statusDetail, setStatusDetail] = useState<string>('Issuing secure single-use launch ticket...');
  const [lastEvent, setLastEvent] = useState<string | null>(null);
  const [launchAttempt, setLaunchAttempt] = useState(0);

  const iframeSrc = useMemo(() => {
    if (!launchData) return null;
    if (!inviteRoom) return launchData.gameUrl;
    try {
      const url = new URL(launchData.gameUrl);
      url.searchParams.set('room', inviteRoom);
      return url.toString();
    } catch {
      return launchData.gameUrl;
    }
  }, [launchData, inviteRoom]);

  const launchMutation = useMutation({
    mutationFn: async () => {
      const token = accessTokenRef.current;
      if (!token) {
        throw new Error('Authentication required');
      }
      return apiClient.launchGame(slug, token);
    },
    onSuccess: (data) => {
      ticketSentRef.current = false;
      setLaunchData(data);
      setHandshakeState('WAITING_FOR_GAME_READY');
      setStatusDetail(`Waiting for GAME_READY from ${data.gameOrigin}...`);
    },
    onError: (err) => {
      setHandshakeState('ERROR');
      setStatusDetail(err instanceof Error ? err.message : 'Failed to issue launch ticket');
    },
  });

  const triggerLaunch = useCallback(() => {
    setLaunchData(null);
    setLastEvent(null);
    setHandshakeState('REQUESTING_TICKET');
    setStatusDetail('Issuing secure single-use launch ticket...');
    setLaunchAttempt((n) => n + 1);
    launchMutation.mutate();
  }, [launchMutation]);

  // Only request a launch ticket when opening the page (or changing slug) — never on silent token renewals.
  useEffect(() => {
    if (authLoading || !isAuthenticated || !hasAccessToken || !slug) {
      return;
    }
    triggerLaunch();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [authLoading, isAuthenticated, hasAccessToken, slug]);

  // Strict postMessage v1.0 handshake listener
  useEffect(() => {
    if (!launchData) return;

    const expectedOrigin = launchData.gameOrigin;

    const handleMessage = (event: MessageEvent) => {
      // Mandatory security checks per contracts/game-sdk/postmessage-v1.md
      if (event.origin !== expectedOrigin) {
        return;
      }
      if (!iframeRef.current || event.source !== iframeRef.current.contentWindow) {
        return;
      }

      const data = event.data as Partial<GameEnvelope> | null;
      if (!data || data.protocolVersion !== PROTOCOL_VERSION || typeof data.type !== 'string') {
        return;
      }

      if (data.type === 'GAME_READY') {
        if (ticketSentRef.current) {
          return;
        }
        ticketSentRef.current = true;

        // NEVER send Keycloak OIDC tokens into the iframe; only the opaque single-use launch ticket.
        const envelope: GameEnvelope = {
          protocolVersion: PROTOCOL_VERSION,
          type: 'LAUNCH_TICKET',
          timestamp: new Date().toISOString(),
          payload: {
            launchId: launchData.launchId,
            ticket: launchData.ticket,
            expiresAt: launchData.expiresAt,
          },
        };
        iframeRef.current.contentWindow?.postMessage(envelope, expectedOrigin);
        setHandshakeState('TICKET_SENT');
        setStatusDetail('LAUNCH_TICKET delivered. Waiting for SESSION_ESTABLISHED...');
      } else if (data.type === 'SESSION_ESTABLISHED') {
        const displayName =
          typeof data.payload?.displayName === 'string' ? data.payload.displayName : 'Player';
        setHandshakeState('CONNECTED');
        setStatusDetail(`Connected as ${displayName}`);
      } else if (data.type === 'SESSION_ERROR') {
        const code = typeof data.payload?.code === 'string' ? data.payload.code : 'SESSION_ERROR';
        const message =
          typeof data.payload?.message === 'string' ? data.payload.message : 'Game session failed';
        setHandshakeState('ERROR');
        setStatusDetail(`${code}: ${message}`);
      } else if (data.type === 'GAME_EVENT') {
        const eventName = typeof data.payload?.event === 'string' ? data.payload.event : 'EVENT';
        setLastEvent(`${eventName} (${new Date().toLocaleTimeString()})`);
      }
    };

    window.addEventListener('message', handleMessage);
    return () => window.removeEventListener('message', handleMessage);
  }, [launchData]);

  // 15-second handshake timeout
  useEffect(() => {
    if (handshakeState !== 'WAITING_FOR_GAME_READY' && handshakeState !== 'TICKET_SENT') {
      return;
    }
    const timer = window.setTimeout(() => {
      setHandshakeState('TIMEOUT');
      setStatusDetail(
        `Handshake timed out after 15s waiting for ${launchData?.gameOrigin ?? 'game client'}.`,
      );
    }, HANDSHAKE_TIMEOUT_MS);

    return () => window.clearTimeout(timer);
  }, [handshakeState, launchData]);

  const toggleFullscreen = async () => {
    if (!stageRef.current) return;
    if (document.fullscreenElement) {
      await document.exitFullscreen();
    } else {
      await stageRef.current.requestFullscreen();
    }
  };

  if (authLoading) {
    return (
      <div className="page-container">
        <div className="card center-box">Checking authentication...</div>
      </div>
    );
  }

  if (!isAuthenticated) {
    return (
      <div className="page-container">
        <div className="card center-box">
          <h2>Sign In Required</h2>
          <p>Sign in with your Arcadia account to launch {slug}.</p>
          <button
            type="button"
            className="btn btn-primary"
            onClick={() => void login(`/play/${slug}${location.search}`)}
          >
            Sign In with Keycloak
          </button>
        </div>
      </div>
    );
  }

  return (
    <div className="page-container play-page">
      <div className="play-header">
        <div className="play-header-left">
          <Link to={`/games/${slug}`} className="btn btn-ghost">
            <ArrowLeftIcon width={16} height={16} />
            <span>Back</span>
          </Link>
          <h2>Playing: {slug}</h2>
          <span className={`handshake-badge state-${handshakeState.toLowerCase()}`}>
            {handshakeState}
          </span>
          {inviteRoom && <span className="event-pill">Room: {inviteRoom}</span>}
        </div>

        <div className="play-header-right">
          {lastEvent && <span className="event-pill">Event: {lastEvent}</span>}
          <button type="button" className="btn btn-secondary" onClick={triggerLaunch}>
            <RefreshIcon width={16} height={16} />
            <span>Reload Session</span>
          </button>
          <button type="button" className="btn btn-primary" onClick={() => void toggleFullscreen()}>
            <MaximizeIcon width={16} height={16} />
            <span>Fullscreen</span>
          </button>
        </div>
      </div>

      <div className="handshake-bar">
        <span>{statusDetail}</span>
        {launchData && (
          <code className="muted-text">
            Origin: {launchData.gameOrigin} | Launch ID: {launchData.launchId.slice(0, 8)}
          </code>
        )}
      </div>

      <div ref={stageRef} className="game-stage">
        {launchData && iframeSrc ? (
          <iframe
            key={`${launchData.launchId}-${launchAttempt}`}
            ref={iframeRef}
            src={iframeSrc}
            title={`Arcadia Game - ${slug}`}
            className="game-iframe"
            allow="fullscreen; gamepad; clipboard-write"
          />
        ) : (
          <div className="stage-placeholder">
            {handshakeState === 'ERROR' ? (
              <div className="error-box">
                <p>{statusDetail}</p>
                <button type="button" className="btn btn-primary" onClick={triggerLaunch}>
                  Retry Launch
                </button>
              </div>
            ) : (
              <p>Preparing secure game session...</p>
            )}
          </div>
        )}
      </div>
    </div>
  );
}
