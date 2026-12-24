#!/usr/bin/env node
// Pilot's usage log → web/public/stats.json, the numbers on the website.
//   node scripts/export-stats.mjs [--to 2026-10-31] [path/to/usage.jsonl]
// --to: the last day to count. The site shows the challenge, 28 to 31 October 2026.
// Aggregates only: what you said (`text`) and the error messages (which can quote it) never leave this script.
import { readFileSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';
import { parseArgs } from 'node:util';

const { values: options, positionals } = parseArgs({ options: { to: { type: 'string' } }, allowPositionals: true });
const input = positionals[0] ?? join(homedir(), 'Library/Application Support/Pilot/usage.jsonl');
const to = options.to ?? '9999-12-31';
if (!/^\d{4}-\d{2}-\d{2}$/.test(to)) throw new Error(`--to needs a day like 2026-10-31, not "${to}"`);
const output = new URL('../web/public/stats.json', import.meta.url);

const lines = readFileSync(input, 'utf8').split('\n').filter((l) => l.trim());
const all = [];
for (const line of lines) {
  try {
    const { time, source, matched, ok, matchMs, totalMs } = JSON.parse(line);
    all.push({ day: time.slice(0, 10), source, matched, ok, matchMs, totalMs }); // `time` is local, so is the day
  } catch {
    // a line cut off mid-write
  }
}
const log = all.filter((e) => e.day <= to);
if (!log.length) throw new Error(`No commands in ${input}` + (options.to ? ` up to ${to}` : ''));

const percentile = (values, p) => {
  const sorted = values.filter((v) => typeof v === 'number').sort((a, b) => a - b);
  return sorted[Math.max(0, Math.ceil(p * sorted.length) - 1)] ?? null; // nearest rank: a time that really happened
};
const matchTimes = (entries, ...ps) =>
  Object.fromEntries(ps.map((p) => [p === 0.5 ? 'median' : `p${p * 100}`, percentile(entries.map((e) => e.matchMs), p)]));
const count = (keys) => {
  const counts = {};
  for (const k of keys) counts[k] = (counts[k] ?? 0) + 1;
  return counts;
};

// every day from the first to the last, including days with no commands
const byDay = Object.groupBy(log, (e) => e.day);
const days = [];
const first = log.map((e) => e.day).sort()[0];
const last = log.map((e) => e.day).sort().at(-1);
for (let d = new Date(`${first}T00:00:00Z`); d.toISOString().slice(0, 10) <= last; d.setUTCDate(d.getUTCDate() + 1)) {
  const date = d.toISOString().slice(0, 10);
  days.push({ date, commands: byDay[date]?.length ?? 0, ok: byDay[date]?.filter((e) => e.ok).length ?? 0 });
}

const ran = log.filter((e) => e.matched.length); // unmatched ones did nothing, so their totalMs is only the match
const ok = log.filter((e) => e.ok);
const failed = log.filter((e) => !e.ok); // not understood, or it couldn't be done on the Mac
// match times on a log scale, in ms: from ≤ time < to (the last bucket is only there if something was that slow)
const edges = [0, 0.5, 1, 2, 5, 10, 20, 50, 100, 200, 500, Infinity];
const between = (entries, a, b) => entries.filter((e) => e.matchMs >= a && e.matchMs < b).length;
const histogram = edges
  .slice(1)
  .map((to, i) => ({ from: edges[i], to, ran: between(ok, edges[i], to), missed: between(failed, edges[i], to) }))
  .filter((b) => b.to < Infinity || b.ran + b.missed);
const now = new Date();
const offset = -now.getTimezoneOffset();
const pad = (n) => String(Math.floor(Math.abs(n))).padStart(2, '0');
const stats = {
  exportedAt: `${new Date(now.getTime() + offset * 60000).toISOString().slice(0, 19)}${offset < 0 ? '-' : '+'}${pad(offset / 60)}:${pad(offset % 60)}`,
  firstDay: first,
  lastDay: last,
  commands: log.length,
  ok: ok.length,
  failed: failed.length,
  chains: log.filter((e) => e.matched.length > 1).length, // two or more steps: a chain or a macro
  sources: count(log.map((e) => e.source)), // wispr: Wispr typed it (held key or wake word), voice: Pilot's own hearing ran it, bar: the command bar
  days,
  top: Object.entries(count(log.flatMap((e) => e.matched)))
    .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
    .slice(0, 10)
    .map(([id, n]) => ({ id, count: n })),
  matchMs: matchTimes(log, 0.5, 0.95), // everything said
  ranMs: matchTimes(ok, 0.5, 0.9, 0.95), // the ones that ran
  missedMs: matchTimes(failed, 0.5, 0.9, 0.95), // the ones that didn't: a miss also reads the front app's menus
  histogram,
  totalMs: { median: percentile(ran.map((e) => e.totalMs), 0.5), p95: percentile(ran.map((e) => e.totalMs), 0.95) },
};

writeFileSync(output, JSON.stringify(stats, null, 2) + '\n');
console.log(`${stats.commands} commands (${first} to ${last}) → ${output.pathname}`);
