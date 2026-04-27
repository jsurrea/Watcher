#!/usr/bin/env bash
# test-event.sh — Simulates an assault event with synthetic biometric data.
# Usage:
#   ./test-event.sh               # target localhost:3000
#   ./test-event.sh http://host:PORT

set -euo pipefail

BASE_URL="${1:-http://localhost:3000}"
ENDPOINT="${BASE_URL}/api/event"

# Synthetic 5-second Opus audio payload (base64 of a 1-byte placeholder).
# Replace with a real base64-encoded .wav or .opus clip to test Whisper.
FAKE_AUDIO_B64="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"

SESSION_ID=$(python3 -c "import uuid; print(uuid.uuid4())" 2>/dev/null \
  || uuidgen 2>/dev/null \
  || cat /proc/sys/kernel/random/uuid 2>/dev/null \
  || echo "550e8400-e29b-41d4-a716-446655440000")

NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
T1=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

PAYLOAD=$(cat <<EOF
{
  "deviceId": "watch-sim-001",
  "sessionId": "${SESSION_ID}",
  "timestamp": "${NOW}",
  "eventType": "anomaly",
  "telemetry": {
    "hrSeries": [
      {"t": "${T1}", "bpm": 148},
      {"t": "${T1}", "bpm": 155},
      {"t": "${T1}", "bpm": 162},
      {"t": "${T1}", "bpm": 158},
      {"t": "${T1}", "bpm": 165}
    ],
    "hrBaseline": 68,
    "hrvMs": 12.3,
    "motionFeatures": {
      "maxImpact": 5.8,
      "avgMagnitude": 3.2,
      "jerkPeak": 4.1
    }
  },
  "location": {
    "lat": 4.6097,
    "lng": -74.0817,
    "accuracy": 8.0
  },
  "audioBase64": "${FAKE_AUDIO_B64}"
}
EOF
)

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Watcher — Synthetic Assault Event Test"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Endpoint : ${ENDPOINT}"
echo "  Session  : ${SESSION_ID}"
echo "  Time     : ${NOW}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

RESPONSE=$(curl -s -w "\n%{http_code}" \
  -X POST "${ENDPOINT}" \
  -H "Content-Type: application/json" \
  -d "${PAYLOAD}")

HTTP_CODE=$(echo "${RESPONSE}" | tail -n1)
BODY=$(echo "${RESPONSE}" | sed '$d')

echo "HTTP ${HTTP_CODE}"
echo ""
echo "${BODY}" | python3 -m json.tool 2>/dev/null || echo "${BODY}"
echo ""

if [ "${HTTP_CODE}" = "200" ]; then
  echo "✅ Event accepted"
  CLASSIFICATION=$(echo "${BODY}" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('classification','?'))" 2>/dev/null || echo "?")
  CONFIDENCE=$(echo "${BODY}" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('confidence','?'))" 2>/dev/null || echo "?")
  ALERT=$(echo "${BODY}" | python3 -c "import sys,json; d=json.load(sys.stdin); print('YES 🚨' if d.get('alertSent') else 'no')" 2>/dev/null || echo "?")
  echo "  Classification : ${CLASSIFICATION}"
  echo "  Confidence     : ${CONFIDENCE}"
  echo "  Alert sent     : ${ALERT}"
else
  echo "❌ Request failed (HTTP ${HTTP_CODE})"
fi
echo ""
echo "Session history: ${BASE_URL}/api/sessions/${SESSION_ID}"
echo "Dashboard      : ${BASE_URL}/"
