import { useEffect, useState } from 'react';

interface Times {
  median: number;
  p90: number;
  p95: number;
}
/** web/public/stats.json, written by scripts/export-stats.mjs from Pilot's usage log. Counts and timings only. */
export interface Stats {
  sample?: true; // stats.example.json: made-up numbers, labelled on the page
  exportedAt: string;
  firstDay: string;
  lastDay: string;
  commands: number;
  ok: number;
  failed: number;
  chains: number;
  sources: Partial<Record<'wispr' | 'voice' | 'bar', number>>;
  days: { date: string; commands: number; ok: number }[];
  top: { id: string; count: number }[];
  matchMs: { median: number; p95: number }; // everything said
  ranMs: Times; // the ones that ran
  missedMs: Times; // the ones that didn't
  histogram: { from: number; to: number; ran: number; missed: number }[]; // match time in ms
  totalMs: { median: number; p95: number }; // matched, then done on the Mac
}

async function load(path: string): Promise<Stats | undefined> {
  try {
    const r = await fetch(path);
    return r.ok ? ((await r.json()) as Stats) : undefined;
  } catch {
    return undefined; // missing, or the host sent the page instead of JSON
  }
}
const stats = load('/stats.json').then((s) => s ?? load('/stats.example.json'));

export function useStats() {
  const [value, setValue] = useState<Stats>();
  useEffect(() => {
    void stats.then(setValue);
  }, []);
  return value;
}
export const count = (n: number) => n.toLocaleString('en-GB');
