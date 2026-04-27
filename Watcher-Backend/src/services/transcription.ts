import fs from "fs";
import os from "os";
import path from "path";
import { logger } from "../logger";

// TODO: Set OPENAI_API_KEY in .env to enable real Whisper transcription.
// Without it, a placeholder string is returned so the rest of the pipeline
// works end-to-end during development.

export async function transcribeAudio(audioBase64: string): Promise<string> {
  const apiKey = process.env.OPENAI_API_KEY;
  if (!apiKey) {
    logger.warn("OPENAI_API_KEY not set — returning placeholder transcription");
    return "[PLACEHOLDER TRANSCRIPT: audio transcription unavailable]";
  }

  const audioBuffer = Buffer.from(audioBase64, "base64");
  const tmpPath = path.join(os.tmpdir(), `watcher-audio-${Date.now()}.wav`);

  try {
    fs.writeFileSync(tmpPath, audioBuffer);

    // Dynamic import keeps the openai package out of the critical path
    // when no key is configured.
    const { default: OpenAI } = await import("openai");
    const client = new OpenAI({ apiKey });

    const fileStream = fs.createReadStream(tmpPath);
    const response = await client.audio.transcriptions.create({
      model: "whisper-1",
      file: fileStream,
      response_format: "text",
    });

    return typeof response === "string" ? response : (response as { text: string }).text;
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    logger.error(`Whisper transcription failed: ${message}`);
    return "[TRANSCRIPT UNAVAILABLE: transcription error]";
  } finally {
    try {
      fs.unlinkSync(tmpPath);
    } catch {
      // temp file cleanup is best-effort
    }
  }
}
