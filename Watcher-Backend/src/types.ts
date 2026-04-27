import { z } from "zod";

// ─── Inbound payload from Watch ─────────────────────────────────────────────

export const HrSampleSchema = z.object({
  t: z.string().datetime({ message: "t must be ISO 8601" }),
  bpm: z.number().int().min(20).max(300),
});

export const MotionFeaturesSchema = z.object({
  maxImpact: z.number().min(0),
  avgMagnitude: z.number().min(0),
  jerkPeak: z.number().min(0),
});

export const TelemetrySchema = z.object({
  hrSeries: z.array(HrSampleSchema).min(1),
  hrBaseline: z.number().int().min(20).max(300),
  hrvMs: z.number().min(0),
  motionFeatures: MotionFeaturesSchema,
});

export const LocationSchema = z.object({
  lat: z.number().min(-90).max(90),
  lng: z.number().min(-180).max(180),
  accuracy: z.number().min(0).optional(),
});

export const EventPayloadSchema = z.object({
  deviceId: z.string().min(1),
  sessionId: z.string().uuid(),
  timestamp: z.string().datetime({ message: "timestamp must be ISO 8601" }),
  eventType: z.enum(["heartbeat", "anomaly", "manual_trigger"]),
  telemetry: TelemetrySchema,
  location: LocationSchema,
  audioBase64: z.string().optional().nullable(),
});

export type HrSample = z.infer<typeof HrSampleSchema>;
export type MotionFeatures = z.infer<typeof MotionFeaturesSchema>;
export type Telemetry = z.infer<typeof TelemetrySchema>;
export type Location = z.infer<typeof LocationSchema>;
export type EventPayload = z.infer<typeof EventPayloadSchema>;

// ─── Claude classification ────────────────────────────────────────────────────

export const ClassificationSchema = z.enum([
  "assault",
  "fall",
  "stress",
  "exercise",
  "false_positive",
  "unclear",
]);

export const ClaudeResultSchema = z.object({
  classification: ClassificationSchema,
  confidence: z.number().min(0).max(1),
  reasoning: z.string(),
  recommendedActions: z.array(z.string()),
});

export type Classification = z.infer<typeof ClassificationSchema>;
export type ClaudeResult = z.infer<typeof ClaudeResultSchema>;

// ─── Stored event (enriched) ─────────────────────────────────────────────────

export interface StoredEvent {
  eventId: string;
  receivedAt: string;
  payload: EventPayload;
  transcript: string | null;
  claudeResult: ClaudeResult;
  alertSent: boolean;
}

// ─── Decision log entry ──────────────────────────────────────────────────────

export interface DecisionLogEntry {
  eventId: string;
  sessionId: string;
  deviceId: string;
  timestamp: string;
  eventType: string;
  classification: string;
  confidence: number;
  reasoning: string;
  recommendedActions: string[];
  alertSent: boolean;
  transcriptAvailable: boolean;
}

// ─── API responses ────────────────────────────────────────────────────────────

export interface EventResponse {
  eventId: string;
  classification: Classification;
  confidence: number;
  alertSent: boolean;
  recommendedActions: string[];
}
