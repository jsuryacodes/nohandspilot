# Benchmark

## What was claimed, and what the log says

The winning version's line was "1.1 ms median over 802 real commands". That mixes two groups. From the same
log, up to the export on 31 October 2026:

| Commands | Count | Median | p90 | p95 |
|---|---|---|---|---|
| Everything said to Pilot | 1,140 | 1.1 ms | 19 ms | 87.3 ms |
| The ones that ran | 802 | 1.0 ms | 2.2 ms | 8.7 ms |

The whole log on 25 December 2026 (28 October to 18 December):

| Commands | Count | Median | p90 | p95 | Max |
|---|---|---|---|---|---|
| Everything said to Pilot | 1,151 | 1.2 ms | 20.9 ms | 89 ms | 323.8 ms |
| The ones that ran | 808 | 1.0 ms | 2.2 ms | 8.7 ms | 190.1 ms |
| The ones that didn't | 343 | 8.5 ms | 103.5 ms | 131.5 ms | 323.8 ms |

Misses are slow because a sentence that matches nothing is also looked for in the front app's menus, which
Pilot reads for up to 150 ms.

These are `matchMs` from Pilot's own usage log: from the moment it has the text until it has a plan, on the Mac
it's used on. Transcription (Wispr Flow) and doing the command aren't in it.

## Baseline before the redesign

Tag `v1-hackathon-winner`, on an Apple silicon MacBook with macOS 26.4 and Swift 6.3:

- BrainCheck: all checks passed; 0.91, 0.92 and 1.02 ms for a two-step sentence in three runs.
- Website: 308 unit tests and 2 browser tests passed, no lint errors, 185.8 KB of JavaScript (gzipped).

Not done yet: a tool that replays the log through both versions, for a fair before and after.
