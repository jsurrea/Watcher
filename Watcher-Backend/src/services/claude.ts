import Anthropic from "@anthropic-ai/sdk";
import { ClaudeResult, ClaudeResultSchema, EventPayload } from "../types";
import { logger } from "../logger";

const MODEL = "claude-opus-4-7";

const client = new Anthropic({
  apiKey: process.env.ANTHROPIC_API_KEY,
});

const classifyTool: Anthropic.Tool = {
  name: "classify_situation",
  description:
    "Classify the biometric situation detected by an Apple Watch and recommend actions.",
  input_schema: {
    type: "object" as const,
    properties: {
      classification: {
        type: "string",
        enum: ["assault", "fall", "stress", "exercise", "false_positive", "unclear"],
        description: "Primary classification of the detected situation.",
      },
      confidence: {
        type: "number",
        description: "Confidence score between 0 and 1.",
      },
      reasoning: {
        type: "string",
        description:
          "Step-by-step reasoning explaining how biometric signals led to this classification.",
      },
      recommended_actions: {
        type: "array",
        items: { type: "string" },
        description: "Ordered list of recommended actions for the system to take.",
      },
    },
    required: ["classification", "confidence", "reasoning", "recommended_actions"],
  },
};

function buildPrompt(payload: EventPayload, transcript: string | null): string {
  const { telemetry, location, eventType, timestamp, deviceId } = payload;
  const { hrSeries, hrBaseline, hrvMs, motionFeatures } = telemetry;

  const hrSummary = hrSeries
    .map((s) => `${s.t}: ${s.bpm} bpm`)
    .join(", ");

  const motionContext = [
    `maxImpact=${motionFeatures.maxImpact.toFixed(2)} g`,
    `avgMagnitude=${motionFeatures.avgMagnitude.toFixed(2)} g`,
    `jerkPeak=${motionFeatures.jerkPeak.toFixed(2)} g/s`,
  ].join(", ");

  const audioSection = transcript
    ? `Audio transcript: "${transcript}"`
    : "Audio: not present in this event";

  return `You are the safety analysis engine for Watcher, a proactive danger detection system running on Apple Watch.

Analyze the following biometric event and classify the user's situation.

## Event metadata
- Device ID: ${deviceId}
- Timestamp: ${timestamp}
- Event type: ${eventType}

## Biometric data
- Heart rate series: ${hrSummary}
- HR baseline (resting): ${hrBaseline} bpm
- HRV: ${hrvMs} ms
- Motion — ${motionContext}

## Location
- Coordinates: ${location.lat}, ${location.lng}${location.accuracy != null ? ` (accuracy ±${location.accuracy} m)` : ""}

## Audio
- ${audioSection}

## Classification guide
| Situation      | Typical signals |
|----------------|-----------------|
| assault        | Sudden HR spike far above baseline, high impact (maxImpact > 2 g), high jerk, possible distress audio |
| fall           | Very high maxImpact (> 3 g), sudden HR change, possible audio of impact/cry |
| stress         | Elevated HR (20–40 bpm above baseline), low HRV, minimal motion |
| exercise       | Elevated HR, high avgMagnitude, rhythmic jerk pattern, no distress audio |
| false_positive | All signals within normal bounds; event type may have been triggered spuriously |
| unclear        | Contradictory or insufficient signals to determine situation |

Call the classify_situation tool with your analysis.`;
}

export async function classifySituation(
  payload: EventPayload,
  transcript: string | null
): Promise<ClaudeResult> {
  const prompt = buildPrompt(payload, transcript);

  logger.info(`Calling Claude ${MODEL} for event from device ${payload.deviceId}`);

  const response = await client.messages.create({
    model: MODEL,
    max_tokens: 1024,
    tools: [classifyTool],
    tool_choice: { type: "any" },
    messages: [{ role: "user", content: prompt }],
  });

  const toolUse = response.content.find(
    (block): block is Anthropic.ToolUseBlock => block.type === "tool_use"
  );

  if (!toolUse) {
    throw new Error("Claude did not call the classify_situation tool");
  }

  // Claude returns snake_case; normalise to camelCase before Zod validation.
  const raw = toolUse.input as Record<string, unknown>;
  const normalised = {
    ...raw,
    recommendedActions: raw["recommendedActions"] ?? raw["recommended_actions"] ?? [],
  };

  const parsed = ClaudeResultSchema.safeParse(normalised);
  if (!parsed.success) {
    throw new Error(
      `Claude tool output failed validation: ${parsed.error.message}`
    );
  }

  return parsed.data;
}
