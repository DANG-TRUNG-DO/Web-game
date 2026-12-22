package com.arcadia.cardwar.pvp.ws;

import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.ConcurrentWebSocketSessionDecorator;

import java.io.IOException;
import java.time.Instant;
import java.util.UUID;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.ScheduledFuture;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;

/**
 * Per-connection WebSocket session state with bounded async outbound queue,
 * rate limiting, auth timeout handle, and stalled-send watchdog timestamp.
 */
final class PvpSessionBinding {

    static final int OUTBOUND_QUEUE_LIMIT = 64;
    static final int WS_SEND_TIME_LIMIT_MS = 5000;
    static final int WS_SEND_BUFFER_LIMIT_BYTES = 65536;

    final WebSocketSession session;
    volatile UUID playerId;
    volatile String roomCode;
    volatile ScheduledFuture<?> authTimeoutTask;
    volatile long activeSendStartedMs = 0L;

    private final ConcurrentLinkedQueue<String> outboundQueue = new ConcurrentLinkedQueue<>();
    private final AtomicInteger outboundCount = new AtomicInteger(0);
    private final AtomicBoolean flushing = new AtomicBoolean(false);

    private long rateWindowStartSec = 0;
    private int rateWindowCount = 0;

    PvpSessionBinding(WebSocketSession rawSession) {
        this.session = decorate(rawSession);
    }

    static WebSocketSession decorate(WebSocketSession raw) {
        if (raw instanceof ConcurrentWebSocketSessionDecorator) {
            return raw;
        }
        return new ConcurrentWebSocketSessionDecorator(raw, WS_SEND_TIME_LIMIT_MS, WS_SEND_BUFFER_LIMIT_BYTES);
    }

    void cancelAuthTimeout() {
        ScheduledFuture<?> task = authTimeoutTask;
        if (task != null) {
            task.cancel(false);
            authTimeoutTask = null;
        }
    }

    synchronized boolean allowMessage(int maxPerSec) {
        long nowSec = Instant.now().getEpochSecond();
        if (nowSec != rateWindowStartSec) {
            rateWindowStartSec = nowSec;
            rateWindowCount = 0;
        }
        rateWindowCount++;
        return rateWindowCount <= maxPerSec;
    }

    void enqueueOutbound(String json, ExecutorService executor) {
        if (!session.isOpen()) return;
        if (outboundCount.incrementAndGet() > OUTBOUND_QUEUE_LIMIT) {
            outboundCount.decrementAndGet();
            forceClose(CloseStatus.POLICY_VIOLATION);
            return;
        }
        outboundQueue.offer(json);
        if (flushing.compareAndSet(false, true)) {
            executor.execute(this::drainOutbound);
        }
    }

    boolean isSendStalled(long nowMs, long maxSendMs) {
        long started = activeSendStartedMs;
        return started > 0L && (nowMs - started) > maxSendMs;
    }

    void forceClose(CloseStatus status) {
        cancelAuthTimeout();
        if (session.isOpen()) {
            try {
                session.close(status);
            } catch (IOException ignored) {
            }
        }
    }

    private void drainOutbound() {
        try {
            while (true) {
                String next = outboundQueue.poll();
                if (next == null) {
                    activeSendStartedMs = 0L;
                    flushing.set(false);
                    if (outboundQueue.isEmpty() || !flushing.compareAndSet(false, true)) {
                        return;
                    }
                    continue;
                }
                outboundCount.decrementAndGet();
                if (session.isOpen()) {
                    activeSendStartedMs = System.currentTimeMillis();
                    try {
                        session.sendMessage(new TextMessage(next));
                    } finally {
                        activeSendStartedMs = 0L;
                    }
                }
            }
        } catch (IOException ex) {
            activeSendStartedMs = 0L;
            flushing.set(false);
        }
    }
}
