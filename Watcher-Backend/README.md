# Watcher Backend

Proactive danger detection backend for Apple Watch biometric events.

## Architecture

```
Watch/iPhone → POST /api/event
                  ↓
         Validate (Zod)
                  ↓
    [audio?] → Whisper (OpenAI)
                  ↓
         Claude Opus 4.7
         classify_situation tool
                  ↓
      assault|fall + confidence > 0.7?
                  ↓ yes
         Twilio SMS → emergency contact
                  ↓
    Store event + append decisions.log
                  ↓
         JSON response → Watch
```

## Setup

### 1. Install dependencies

```bash
npm install
```

### 2. Configure environment

```bash
cp .env.example .env
# Edit .env and fill in your keys
```

| Variable | Required | Description |
|----------|----------|-------------|
| `ANTHROPIC_API_KEY` | ✅ | Anthropic API key |
| `TWILIO_ACCOUNT_SID` | ✅ for SMS | Twilio account SID |
| `TWILIO_AUTH_TOKEN` | ✅ for SMS | Twilio auth token |
| `TWILIO_FROM_NUMBER` | ✅ for SMS | Twilio phone number (E.164) |
| `EMERGENCY_CONTACT_NUMBER` | ✅ for SMS | Destination phone (E.164) |
| `OPENAI_API_KEY` | ⬜ optional | Enable real Whisper transcription |
| `PORT` | ⬜ optional | HTTP port (default: 3000) |

### 3. Run in development

```bash
npm run dev
```

- Dashboard: http://localhost:3000/
- API: http://localhost:3000/api/event

## API Reference

### POST /api/event

Receives a biometric event from the Apple Watch.

**Request body** (`application/json`, up to 10 MB):

```jsonc
{
  "deviceId": "string",
  "sessionId": "uuid",
  "timestamp": "2024-04-25T14:30:00Z",   // ISO 8601
  "eventType": "heartbeat | anomaly | manual_trigger",
  "telemetry": {
    "hrSeries": [{ "t": "iso8601", "bpm": 95 }],
    "hrBaseline": 72,
    "hrvMs": 28.5,
    "motionFeatures": {
      "maxImpact": 4.2,      // g-force
      "avgMagnitude": 1.1,   // g-force
      "jerkPeak": 0.8        // g/s
    }
  },
  "location": { "lat": 4.6097, "lng": -74.0817, "accuracy": 5.0 },
  "audioBase64": "..."       // optional; base64-encoded .opus or .wav (≤30 s)
}
```

**Response** `200 OK`:

```json
{
  "eventId": "uuid",
  "classification": "assault",
  "confidence": 0.92,
  "alertSent": true,
  "recommendedActions": ["Contact emergency services", "..."]
}
```

### GET /api/sessions/:id

Returns the full event history for a session (useful for debugging).

### GET /api/events/recent

Returns the last 20 events across all sessions (used by the dashboard).

## End-to-end test

```bash
# Make sure the server is running first
npm run dev

# In a second terminal:
./test-event.sh
# Or against a remote server:
./test-event.sh https://your-deployment.vercel.app
```

The script sends a synthetic assault event (HR spike to 165 bpm from baseline 68, maxImpact 5.8 g) and prints the classification result.

## Audit log

Every Claude decision is appended to `decisions.log` as a JSON line:

```jsonc
{
  "eventId": "uuid",
  "sessionId": "uuid",
  "deviceId": "...",
  "timestamp": "...",
  "eventType": "anomaly",
  "classification": "assault",
  "confidence": 0.92,
  "reasoning": "...",
  "recommendedActions": ["..."],
  "alertSent": true,
  "transcriptAvailable": false
}
```

## Classification categories

| Label | Meaning |
|-------|---------|
| `assault` | Physical attack detected — alert if confidence > 0.7 |
| `fall` | Fall event — alert if confidence > 0.7 |
| `stress` | Elevated stress (no alert) |
| `exercise` | Normal physical activity |
| `false_positive` | Spurious trigger |
| `unclear` | Insufficient signal |

## Production notes

- Events are stored **in memory** (restart clears them). For production, replace `src/store.ts` with a database-backed implementation.
- The `decisions.log` file grows unboundedly. Add log rotation in production.
- Set `express.json({ limit })` higher if you encounter payload-too-large errors with long HR series.
