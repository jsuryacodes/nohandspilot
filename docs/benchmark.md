# Benchmark

How long Pilot takes to turn a sentence into a plan: which commands, in which app, in what order. Transcription
(Wispr Flow) comes before that and doing the commands comes after. Neither is in these numbers.

## Before and after the redesign

1,151 real sentences from my usage log (28 October to 18 December 2026), replayed through the matcher of the winning
version (tag `v1-hackathon-winner`) and through this one. Apple M2 Pro, macOS 26.4, 234 installed apps.

| Milliseconds | | Count | Median | p90 | p95 | p99 | Max |
|---|---|---|---|---|---|---|---|
| Commands that ran | before | 808 | 0.269 | 0.637 | 2.601 | 9.394 | 23.312 |
| | after | 808 | **0.020** | 0.040 | 0.114 | 0.234 | 0.468 |
| Ones that didn't | before | 343 | 0.594 | 2.706 | 3.679 | 15.802 | 28.038 |
| | after | 343 | **0.064** | 0.121 | 0.169 | 0.310 | 0.465 |
| All of them | before | 1,151 | 0.292 | 1.739 | 2.906 | 14.357 | 28.038 |
| | after | 1,151 | **0.025** | 0.085 | 0.136 | 0.284 | 0.468 |
| After a pause | before | 32 | 1.689 | 3.107 | 7.507 | 9.481 | 9.481 |
| | after | 32 | **0.465** | 0.727 | 1.232 | 1.363 | 1.363 |

Three runs of each, taking turns, so neither had the warmer machine. Each cell is the middle one of the three.

The "after a pause" rows are the middle of four more rounds, taken later the same day. They depend on how far the processor has
slowed down: an earlier session gave 0.526 before and 0.115 after. Both times the new one was about four times faster.

"After a pause" is the closest to real use. The other rows are a hot loop, but by the time you speak a command the
processor has slowed down and its caches are cold.

**The plans are the same.** Both versions got the same 30,155 inputs: every real sentence with no app, Chrome, Claude and
Finder in front and with "Pilot" required, plus 24,400 generated or odd ones. They differ on 13, all for one reason: a comma
before "and" ("open Chrome, new tab, and search for cats") used to break a chain and doesn't any more. One of the 13 is a
real sentence, and it had failed. The TypeScript matcher on the website agrees with the Swift one on all 30,155.

**Where the time went:** regular expressions compiled again for every sentence, every macro name split into words again,
every command copied while looping over 400 phrases, and each unknown word compared with every installed app.

## Run it

In `app/`:

```
swift run -c release Bench ~/Library/Application\ Support/Pilot/usage.jsonl
swift run -c release Bench        # no log of your own? The sentences in commands/cases.json
```

It takes about 15 seconds and prints counts and times, never a sentence. "Replay" starts a fresh matcher ten times and
plays the list in order, because an app name costs more the first time it's said. A sentence's time is its median over
those ten rounds.

## The live log, and a correction

Pilot also times itself on every real command (`matchMs` in its usage log). The winning version's line was "1.1 ms median
over 802 real commands". That mixes two groups. From the same log, up to the export on 31 October 2026:

| Commands | Count | Median | p90 | p95 |
|---|---|---|---|---|
| Everything said to Pilot | 1,140 | 1.1 ms | 19 ms | 87.3 ms |
| The ones that ran | 802 | 1.0 ms | 2.2 ms | 8.7 ms |
| The ones that didn't | 338 | 8.5 ms | 100.3 ms | 132 ms |

The live number is higher than the replay of the same version, because it includes things the replay leaves out:

- **The front app's menus.** A sentence that matches nothing is also looked for in the menus, which Pilot reads through
  Accessibility for up to 150 ms. That's nearly all of the slow tail, and a faster matcher doesn't change it.
- **Checking whether commands.json changed**, and now and then loading it again.
- **A cold processor**, as above.

There's no live number for the new version yet: it needs days of real use.
