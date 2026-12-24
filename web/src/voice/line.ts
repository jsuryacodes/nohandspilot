// The voice line: one stroke, as thick as you're loud. Pure, so it's tested without a browser.
import type { Part } from '../brain/readback';
import lines from './lines.json';

/** An example command read by macOS's own voice (web/scripts/voice-lines.swift): its loudness every 20 ms, 0 to 1,
 *  and when each word starts and ends, in seconds. */
export interface Line {
  text: string;
  seconds: number;
  level: number[];
  words: { text: string; from: number; to: number }[];
}
export const STEP = 0.02;

const bare = (s: string) => s.toLowerCase().replace(/[^\p{L}\p{N} ]/gu, '');
/** The measured line for a command, if it's one of the examples ("Pilot" and punctuation don't matter). */
export const lineFor = (command: string) =>
  (lines as Line[]).find((l) => bare(l.text).replace(/^pilot /, '') === bare(command));

/** The stretch of a line each shown word was spoken in, part by part. A word can be two spoken ones ("search for"). */
export function align(line: Line, parts: Part[]): { from: number; to: number }[][] {
  const spoken = line.words.filter((w) => bare(w.text).trim());
  let i = bare(spoken[0]?.text ?? '') === 'pilot' ? 1 : 0;
  return parts.map((p) =>
    p.words.map((w) => {
      const n = w.text.split(' ').length;
      const first = spoken[Math.min(i, spoken.length - 1)];
      const last = spoken[Math.min(i + n - 1, spoken.length - 1)];
      i += n;
      return { from: first.from, to: last.to };
    }),
  );
}

/** The outline of a stroke through `level`, `width` × `height`, never thinner than `min`. */
export function stroke(level: number[], width: number, height: number, min = 3): string {
  if (level.length < 2) return '';
  const dx = width / (level.length - 1);
  const mid = height / 2;
  const half = level.map((v) => (min + Math.max(0, Math.min(1, v)) * (height - min)) / 2);
  const n = (v: number) => v.toFixed(1);
  // smooth: a curve through the midpoints between samples, along the top and back along the bottom
  const edge = (sign: 1 | -1) => {
    const ys = half.map((h) => mid + sign * h);
    return ys.slice(0, -1).map((y, i) => {
      const x = i * dx;
      return [x, y, x + dx / 2, (y + ys[i + 1]) / 2] as const;
    });
  };
  const top = edge(-1).map(([cx, cy, x, y]) => `Q${n(cx)} ${n(cy)} ${n(x)} ${n(y)}`);
  const back = edge(1)
    .reverse()
    .map(([cx, cy, x, y]) => `L${n(x)} ${n(y)}Q${n(x)} ${n(y)} ${n(cx)} ${n(cy)}`);
  return `M0 ${n(mid)}${top.join('')}L${n(width)} ${n(mid)}${back.join('')}Z`;
}

/** Loudness as the eye reads it: speech sits close to its loudest most of the time, so the top is spread out. The
 *  ends taper, like a brush set down and lifted. */
export const brush = (level: number[]) => [0, ...level.map((v) => v ** 3.2 * 0.95), 0];

/** Fewer samples, each the loudest of its group: what the eye would keep. */
export function thin(level: number[], count: number): number[] {
  if (level.length <= count) return level;
  const size = level.length / count;
  return Array.from({ length: count }, (_, i) =>
    Math.max(
      ...level.slice(
        Math.floor(i * size),
        Math.max(Math.floor(i * size) + 1, Math.floor((i + 1) * size)),
      ),
    ),
  );
}
