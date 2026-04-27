import { Router, Request, Response } from "express";
import crypto from "crypto";
import {
  EventPayloadSchema,
  EventResponse,
  StoredEvent,
} from "../types";
import { transcribeAudio } from "../services/transcription";
import { classifySituation } from "../services/claude";
import { shouldAlert, sendEmergencySms } from "../services/twilio";
import { appendEvent } from "../store";
import { logger, logDecision } from "../logger";

export const eventRouter = Router();

eventRouter.post("/", async (req: Request, res: Response): Promise<void> => {
  // ── 1. Validate payload ───────────────────────────────────────────────────
  const parsed = EventPayloadSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({
      error: "Invalid event payload",
      details: parsed.error.flatten(),
    });
    return;
  }

  const payload = parsed.data;
  const eventId = crypto.randomUUID();

  logger.info(
    `Event received — id=${eventId} device=${payload.deviceId} type=${payload.eventType}`
  );

  // ── 2. Transcribe audio if present ────────────────────────────────────────
  let transcript: string | null = null;
  if (payload.audioBase64) {
    try {
      transcript = await transcribeAudio(payload.audioBase64);
      logger.info(`Transcription complete for event ${eventId}`);
    } catch (err) {
      const msg = err instanceof Error ? err.message : String(err);
      logger.error(`Transcription error for event ${eventId}: ${msg}`);
      // Non-fatal — continue classification without transcript
    }
  }

  // ── 3. Classify with Claude ───────────────────────────────────────────────
  let claudeResult;
  try {
    claudeResult = await classifySituation(payload, transcript);
    logger.info(
      `Claude classified event ${eventId} as ${claudeResult.classification} ` +
        `(confidence=${claudeResult.confidence.toFixed(2)})`
    );
  } catch (err) {
    const msg = err instanceof Error ? err.message : String(err);
    logger.error(`Claude classification failed for event ${eventId}: ${msg}`);
    res.status(502).json({ error: "Classification service unavailable", detail: msg });
    return;
  }

  // ── 4. Send SMS alert if danger threshold met ─────────────────────────────
  let alertSent = false;
  if (shouldAlert(claudeResult.classification, claudeResult.confidence)) {
    try {
      await sendEmergencySms(
        claudeResult.classification,
        payload.deviceId,
        payload.location,
        payload.timestamp
      );
      alertSent = true;
    } catch {
      // Error already logged inside sendEmergencySms
    }
  }

  // ── 5. Persist event ──────────────────────────────────────────────────────
  const stored: StoredEvent = {
    eventId,
    receivedAt: new Date().toISOString(),
    payload,
    transcript,
    claudeResult,
    alertSent,
  };
  appendEvent(stored);

  // ── 6. Audit log ──────────────────────────────────────────────────────────
  logDecision({
    eventId,
    sessionId: payload.sessionId,
    deviceId: payload.deviceId,
    timestamp: payload.timestamp,
    eventType: payload.eventType,
    classification: claudeResult.classification,
    confidence: claudeResult.confidence,
    reasoning: claudeResult.reasoning,
    recommendedActions: claudeResult.recommendedActions,
    alertSent,
    transcriptAvailable: transcript !== null,
  });

  // ── 7. Respond ────────────────────────────────────────────────────────────
  const response: EventResponse = {
    eventId,
    classification: claudeResult.classification,
    confidence: claudeResult.confidence,
    alertSent,
    recommendedActions: claudeResult.recommendedActions,
  };

  res.status(200).json(response);
});
