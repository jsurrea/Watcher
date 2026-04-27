import { StoredEvent } from "./types";

const RECENT_EVENTS_LIMIT = 20;

const sessionMap = new Map<string, StoredEvent[]>();
const recentEvents: StoredEvent[] = [];

export function appendEvent(event: StoredEvent): void {
  const existing = sessionMap.get(event.payload.sessionId) ?? [];
  sessionMap.set(event.payload.sessionId, [...existing, event]);

  recentEvents.unshift(event);
  if (recentEvents.length > RECENT_EVENTS_LIMIT) {
    recentEvents.splice(RECENT_EVENTS_LIMIT);
  }
}

export function getSession(sessionId: string): StoredEvent[] | undefined {
  return sessionMap.get(sessionId);
}

export function getRecentEvents(): StoredEvent[] {
  return [...recentEvents];
}
