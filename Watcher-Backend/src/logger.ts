import fs from "fs";
import path from "path";
import winston from "winston";
import { DecisionLogEntry } from "./types";

const DECISIONS_LOG_PATH = path.resolve(process.cwd(), "decisions.log");

export const logger = winston.createLogger({
  level: "info",
  format: winston.format.combine(
    winston.format.timestamp(),
    winston.format.printf(({ timestamp, level, message }) => {
      return `[${timestamp}] ${level.toUpperCase()}: ${message}`;
    })
  ),
  transports: [new winston.transports.Console()],
});

export function logDecision(entry: DecisionLogEntry): void {
  const line = JSON.stringify(entry) + "\n";
  fs.appendFile(DECISIONS_LOG_PATH, line, (err) => {
    if (err) {
      logger.error(`Failed to write decision log: ${err.message}`);
    }
  });
}
