import twilio from "twilio";
import { Classification, Location } from "../types";
import { logger } from "../logger";

const ALERT_CLASSIFICATIONS = new Set<Classification>(["assault", "fall"]);
const CONFIDENCE_THRESHOLD = 0.7;

function buildSmsBody(
  classification: Classification,
  deviceId: string,
  location: Location,
  timestamp: string
): string {
  const mapsUrl = `https://maps.google.com/?q=${location.lat},${location.lng}`;
  const formatted = new Date(timestamp).toLocaleString("en-US", {
    timeZone: "UTC",
    dateStyle: "medium",
    timeStyle: "long",
  });
  return (
    `ALERTA Watcher: posible ${classification.toUpperCase()} detectado` +
    ` para dispositivo ${deviceId}.` +
    ` Ubicación: ${mapsUrl}.` +
    ` Hora: ${formatted} UTC.`
  );
}

export function shouldAlert(
  classification: Classification,
  confidence: number
): boolean {
  return ALERT_CLASSIFICATIONS.has(classification) && confidence > CONFIDENCE_THRESHOLD;
}

export async function sendEmergencySms(
  classification: Classification,
  deviceId: string,
  location: Location,
  timestamp: string
): Promise<void> {
  const accountSid = process.env.TWILIO_ACCOUNT_SID;
  const authToken = process.env.TWILIO_AUTH_TOKEN;
  const from = process.env.TWILIO_FROM_NUMBER;
  const to = process.env.EMERGENCY_CONTACT_NUMBER;

  if (!accountSid || !authToken || !from || !to) {
    logger.warn(
      "Twilio env vars not fully configured — SMS alert skipped. " +
        "Set TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN, TWILIO_FROM_NUMBER, EMERGENCY_CONTACT_NUMBER."
    );
    return;
  }

  const twilioClient = twilio(accountSid, authToken);
  const body = buildSmsBody(classification, deviceId, location, timestamp);

  try {
    const message = await twilioClient.messages.create({ from, to, body });
    logger.info(`SMS alert sent — SID: ${message.sid}, to: ${to}`);
  } catch (err) {
    const detail = err instanceof Error ? err.message : String(err);
    logger.error(`Failed to send SMS alert: ${detail}`);
    throw err;
  }
}
