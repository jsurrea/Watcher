import { Router, Request, Response } from "express";
import { getSession, getRecentEvents } from "../store";

export const sessionsRouter = Router();

// GET /api/sessions/:id — full event history for a session (debug)
sessionsRouter.get("/:id", (req: Request, res: Response): void => {
  const { id } = req.params;
  const events = getSession(id);

  if (!events) {
    res.status(404).json({ error: `Session '${id}' not found` });
    return;
  }

  res.json({ sessionId: id, count: events.length, events });
});

// GET /api/events/recent — last 20 events across all sessions (dashboard)
export const recentEventsRouter = Router();

recentEventsRouter.get("/", (_req: Request, res: Response): void => {
  const events = getRecentEvents();
  res.json({ count: events.length, events });
});
