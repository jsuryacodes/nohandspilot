# No Hands Pilot

Use your Mac without touching it. You talk to [Wispr Flow](https://wisprflow.ai), and Pilot does what you said:

> "Pilot, can you open Chrome, new tab, and search for Docker networking?"

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/site-dark.webp">
  <img src="docs/images/site-light.webp" alt="The sentence in big letters, each part turning green as a Mac drawn under it does it: Google Chrome comes forward, ⌘T opens a tab, and the search is typed.">
</picture>

Pilot is a macOS menu-bar app. It catches the text Wispr Flow writes before it lands in your text box, matches it
against a list of commands you can read and edit, and presses the keys or the button for you. There's no AI model in it
and no API key. Dictation that doesn't start with "Pilot" is never touched.

**[Try it in your browser](https://nohandspilot.vercel.app/try)**, or [install it](#install).

## The version that won

<a href="https://youtu.be/gMNiggA7Vck"><img src="docs/images/winning-video.webp" width="460" alt="Watch the two-minute demo on YouTube"></a>

[This is the version that won the Wispr challenge. I've redesigned the UI since.](https://nohandspilot.vercel.app/v1)

It won the Builders Track of No Hands: The Wispr Challenge, by WeMakeDevs and Wispr Flow, in October 2026. That code is
tagged `v1-hackathon-winner`. There's also a [full walkthrough](https://www.youtube.com/watch?v=svUKJ5K3ZRI) (11 minutes).
Pilot isn't affiliated with Wispr.

## What it does

You always see what it heard, what it's about to do, and what it did. The words come down from the top of the screen, out
of the notch if there is one, and fill in as your Mac does them:

![Four states: listening, doing the first of three steps, done, and a sentence with one part it didn't catch](docs/images/states.webp)

| Say "Pilot, …" | It does |
|---|---|
| open Chrome, new tab, search for cats | A chain: each part runs in the app the one before it opened |
| click Sign in | Presses the button, link, tab or row with that name. Two with the same name get numbers |
| show numbers, click 12 | A number on everything you can click, for things without a name |
| duplicate tab, export as PDF | Any menu item of the app in front, by its exact title |
| search for reports in Finder | Runs one app's command from another |
| delete see you soon, select the last three words | Edits text by phrase |
| play Florida on Apple Music, pause | Your library first, then Apple Music's first song |
| when I say focus time, do open Notion, mute | Teaches it a phrase of your own |

There are 139 built-in commands with 493 ways to say them, in
[`commands/commands.json`](commands/commands.json). Edit the file and your next command uses it.

Three ways to start: hold your Wispr Flow key and begin with "Pilot"; press ⌃⌥P for a command bar that shows what a
sentence would do as you type it; or turn on **Listen for "Pilot"** and use no keys at all.

## How it works

```mermaid
flowchart LR
  you([You]) -- voice --> wispr[Wispr Flow]
  name["Wake word<br>hears only its name"] -. starts and stops .-> wispr
  wispr -- "pastes with ⌘V" --> tap["Event tap"]
  tap -- "starts with “Pilot”" --> pilot["Engine"]
  tap -- "anything else" --> box[Your text box]
  bar["Command bar ⌃⌥P"] --> pilot
  json[("commands.json<br>learned.json")] --> brain
  pilot <-- "text in, plan out" --> brain["PilotBrain"]
  pilot -- "each step" --> hands["Hands and Screen<br>keys, clicks, Accessibility"]
  pilot -- "words, steps, progress" --> tongue["Readback<br>heard, doing, done"]
```

1. **Catching it.** Wispr Flow puts its text on the clipboard and sends ⌘V. Pilot watches for a ⌘V sent *by Wispr*, reads
   the text, and swallows the keystroke if it starts with "Pilot" ([Taps.swift](app/Sources/Pilot/Taps.swift)). Your own
   ⌘V is never read. Secure input hides that keystroke, so there Pilot reads Wispr's text from the clipboard and erases
   it from the prompt.
2. **Understanding it.** The Brain ([Brain.swift](app/Sources/PilotBrain/Brain.swift), which opens with the rules)
   splits the sentence at commas and "then", drops small words, applies synonyms, and matches what's left word for word
   against phrases with blanks in them. Only app names may contain a typo. It's a pure function with no macOS in it.
3. **Doing it.** Steps run one at a time on their own queue: key events, media keys, or a press on the actual button through
   Accessibility ([Hands.swift](app/Sources/Pilot/Hands.swift), [Screen.swift](app/Sources/Pilot/Screen.swift)). Each one
   waits for the app it needs to be in front.
4. **Showing it.** The Brain also says which words it used and which part of the sentence made which step
   ([Readback.swift](app/Sources/PilotBrain/Readback.swift)). The app and the website draw that same structure.
5. **No hands.** With listening on, Apple's on-device recognizer hears one word, "Pilot", and Pilot starts Wispr Flow
   through its own link. Wispr writes the whole command. When you go quiet, Pilot stops Wispr and runs its text
   ([WakeWord.swift](app/Sources/Pilot/WakeWord.swift)).

The website runs the same Brain, ported to TypeScript, on the same `commands.json`. One list of cases,
[`commands/cases.json`](commands/cases.json), tests both.

### When it isn't sure, it does nothing

- One part it doesn't know, and no part of the sentence runs.
- When it finds two things with the same name, it numbers them and waits for you to choose.
- Quitting an app takes its exact name.
- It only ever swallows a paste that Wispr sent, and only if it starts with "Pilot" or you called it by name first.
- Whatever you had copied is put back after Pilot borrows the clipboard.
- With listening on, nothing Apple's recognizer hears besides the name is ever run, typed or logged.

## Install

You need macOS 13 or later, [Wispr Flow](https://wisprflow.ai), and Xcode's Command Line Tools
(`xcode-select --install`; full Xcode isn't needed).

```
git clone https://github.com/jsuryacodes/nohandspilot.git
cd nohandspilot
app/build.sh          # builds, signs, installs to ~/Applications/Pilot.app, opens it
```

Pilot opens a short setup: allow Accessibility, add "Pilot" to Wispr Flow's dictionary, and say your first command. Hands-free
is optional, and asks for the microphone and speech recognition.

The first build makes a self-signed certificate in a keychain of its own, so macOS remembers the permission after you
rebuild. Keep the clone where it is: Pilot reads `commands/commands.json` from it. If something doesn't work,
[docs/setup.md](docs/setup.md) has the details.

## Speed

Working out what a sentence means, on 1,151 real ones from my usage log (Apple M2 Pro):

| Milliseconds | Median | p95 |
|---|---|---|
| Sentences that ran, version that won | 0.269 | 2.601 |
| Sentences that ran, now | **0.020** | 0.114 |
| After a pause, as in real use, version that won | 0.526 | 3.698 |
| After a pause, now | **0.115** | 0.463 |

Both versions make the same plan for all 30,155 test inputs except 13, where a comma before "and" used to break a chain.

This is a replay of the matcher alone. Timed inside the app during the challenge, a command that ran took a median 1.0 ms,
and a miss could take 100 ms or more, because Pilot also reads the front app's menus before it gives up. Wispr Flow's own
transcription, about 0.4 s, isn't in any of these. [docs/benchmark.md](docs/benchmark.md) has the method, and a correction to a number
I got wrong the first time.

## Known limits

- **It's literal.** Three in ten of the sentences in my log didn't run (338 of 1,140). Most of those used words that aren't in
  the list, and most of the rest named something it couldn't find on screen. That's the price of never guessing; teaching it a
  phrase takes one sentence.
- **No words while you talk.** Wispr Flow gives its text when you stop, so until then the app can only show how loud you are.
- **Hands-free has a beat.** Hearing the name takes about 0.3 s and Wispr's microphone about 0.37 s more. Words said before
  the voice line appears are lost, and Pilot never makes them up.
- **It leans on Wispr Flow's behaviour**, not on an API: who sent the ⌘V, how the clipboard is marked, and two `wispr-flow://`
  links. An update to Wispr could break that.
- **Clicking needs Accessibility names.** Apps that draw their own interface expose little or nothing. Chrome and Electron
  apps need about 0.3 s the first time. On a very large page Pilot stops reading after 3,000 elements or 0.3 s, so it can
  miss a button, or a second one with the same name.
- **English only**, on phrases written by one person.
- **Not notarized.** You build it yourself, or allow it by hand the first time.
- I use it on one Mac: Apple silicon, macOS 26. It's built for 13 and later, but I haven't tried the older ones.

## What it keeps

Everything stays on your Mac, in `~/Library/Application Support/Pilot`: `usage.jsonl` has each command you gave Pilot, whether
it ran and how long it took, and `debug.log` has what happened to each paste. Dictation that isn't for Pilot is never written
down. The website's numbers are counts and timings exported by
[`scripts/export-stats.mjs`](scripts/export-stats.mjs), without a word of what was said.

## Working on it

```
cd app && swift run BrainCheck          # the matcher's cases; no Xcode needed
cd app && swift run -c release Bench    # how long matching takes, on your log or on the test cases
app/build.sh --no-install               # build app/build/Pilot.app without installing it

cd web && npm ci && npm run dev         # the website, at localhost:5173
npm test && npm run lint && npm run e2e # unit tests, lint, and browser tests with accessibility checks
```

| Where | What |
|---|---|
| `app/Sources/PilotBrain` | The matcher and the readback. Foundation only |
| `app/Sources/Pilot` | The Mac app: taps, wake word, hands, and every screen |
| `commands/` | The commands, and the cases both Brains are tested on |
| `web/` | The website, and the Mac you can talk to at `/try` |
| `docs/` | [Design system](docs/design/system.md), [benchmark](docs/benchmark.md), [setup](docs/setup.md), [testing](docs/testing.md), [build log](docs/progress.md) |

MIT licensed. The typeface is [Commissioner](https://github.com/kosbarts/Commissioner), under the SIL Open Font License.
