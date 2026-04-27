import "dotenv/config";
import express from "express";
import path from "path";
import { eventRouter } from "./routes/event";
import { sessionsRouter, recentEventsRouter } from "./routes/sessions";
import { logger } from "./logger";

const PORT = parseInt(process.env.PORT ?? "3000", 10);

const app = express();

app.use(express.json({ limit: "10mb" }));
app.use(express.static(path.join(__dirname, "..", "public")));

// ── API routes ────────────────────────────────────────────────────────────────
app.use("/api/event", eventRouter);
app.use("/api/sessions", sessionsRouter);
app.use("/api/events/recent", recentEventsRouter);

// ── Dashboard fallback ────────────────────────────────────────────────────────
app.get("/", (_req, res) => {
  res.sendFile(path.join(__dirname, "..", "public", "dashboard.html"));
});

// ── Global error handler ──────────────────────────────────────────────────────
app.use(
  (
    err: Error,
    _req: express.Request,
    res: express.Response,
    _next: express.NextFunction
  ) => {
    logger.error(`Unhandled error: ${err.message}`);
    res.status(500).json({ error: "Internal server error" });
  }
);

app.listen(PORT, () => {
  logger.info(`Watcher backend running on http://localhost:${PORT}`);
  logger.info(`Dashboard: http://localhost:${PORT}/`);
});

export default app;
