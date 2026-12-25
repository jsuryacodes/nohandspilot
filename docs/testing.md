# Testing

## Automatic

```
cd app && swift run BrainCheck                    # the matcher: every case in commands/cases.json
cd app && Tests/run.sh                            # unit tests for the matcher and the app
cd web && npm test && npm run lint && npm run e2e # the same cases in TypeScript, the drawn Mac, then a real browser
app/build/Pilot.app/Contents/MacOS/Pilot --render <folder>   # a picture of every screen in every state
```

What these can't check is macOS itself: event taps, other apps' Accessibility trees, Wispr Flow and the microphone. For
those, build the app and go through the tables below. To run one command from a terminal with Pilot's own permission:
`open -n -g app/build/Pilot.app --args --run "scroll down" --app Safari`.

## By hand

Say each one with Wispr Flow, starting with "Pilot", or type it into the command bar (⌃⌥P).

### Catching Wispr's text

Try these in TextEdit, in a text box in Chrome, and in Claude's message box.

| Say | What should happen |
|---|---|
| "Pilot, open Finder" | No text appears. Finder comes forward, and the tongue shows it done |
| "This is a normal sentence." | It's typed as always. No tongue |
| "Pilot programs are useful." | Nothing is typed. The tongue shows the part it didn't catch |
| Your own ⌘C and ⌘V of "Pilot, open Finder" | Pasted as text, nothing runs |
| Dictate "open Finder" into the command bar | It runs by itself |

### In Terminal, with Secure Keyboard Entry on and off

| Say | What should happen |
|---|---|
| "Pilot, open Chrome" | Chrome comes forward, and the prompt is empty again |
| "Pilot, new tab" | A new Terminal tab |
| "ls minus la" | It's typed at the prompt, nothing else happens |

### Moving around

| Say | In | What should happen |
|---|---|---|
| "scroll down", "scroll up" | a long page | It moves about half a screen, and the pointer goes to the middle of the window |
| "scroll right", "scroll left" | a wide page or sheet | It moves sideways |
| "scroll right across space", "scroll left across space" | a full-screen app | The next desktop or full-screen app slides in |
| "scroll up across space", "scroll down across space" | anywhere | Mission Control, and this app's windows |

### Clicking

| Say | In | What should happen |
|---|---|---|
| "click Downloads" | Finder | Finder shows Downloads |
| "click" and a chat's name | WhatsApp | That chat opens |
| "click Feel Good" | Music, Home | The station opens or plays |
| "click sign in" | a page with two "Sign in" links | Numbers 1 and 2 on just those two. "Click the last one" presses the second |
| "show numbers", then "click" and a number | Chrome | A number on every button, link and tab; that one is pressed and the numbers go |
| "show numbers", then "hide numbers", or wait 20 s | anywhere | The numbers go |
| "press enter" | a text box | Return is pressed; it isn't a click on "enter" |

### Menus

| Say | In | What should happen |
|---|---|---|
| "duplicate tab", "pin tab" | Chrome | That menu item runs |
| "export as PDF" | Preview | The export sheet opens |
| "duplicate" | Chrome | Nothing: a menu item's title has to match exactly |

### Teaching

| Say | What should happen |
|---|---|
| "open a fresh tab" (in Chrome), then "teach that: new tab", then "open a fresh tab" | Not caught, then learned, then a new tab |
| "when I say focus time, do open Finder, full screen", then "focus time" | Learned, then both run |
| "when I say new tab, do mute" | Refused: it already means something |
| "forget focus time" | Forgotten |

### Files, settings and selected text

| Say | What should happen |
|---|---|
| "open file resume" | Your most recently used file with "resume" in its name opens, and the tongue names it |
| "open the nohandspilot folder", "show demo in Finder" | It opens, or is shown selected |
| "open downloads" (from Chrome) | Downloads opens in Finder |
| "open Bluetooth settings" | System Settings opens there |
| Select text, then "search this", "define this", "translate this" or "ask Claude about this" | It's looked up, translated, or sent to Claude |
| "search this" with nothing selected | It says to select some text, and your clipboard is unchanged |

### Editing

| Say | What it presses |
|---|---|
| "select last word", "select last 3 words" | ⌥⇧←, once or three times |
| "select line", "select to start of line", "select to end of line" | ⌘← then ⌘⇧→, ⌘⇧←, ⌘⇧→ |
| "select paragraph" | ⌥↑ then ⌥⇧↓ |
| "cut that", "copy that", "delete that", "undo", "redo" | ⌘X, ⌘C, ⌫, ⌘Z, ⌘⇧Z |
| "delete word", "delete last 3 words", "delete line" | ⌥⌫ once or three times, ⌘⌫ |
| "select / delete / cut / copy see you soon", in a text field | That phrase, the one nearest before the caret |
| "copy link Docs", "copy page link" (Chrome) | The address goes on the clipboard and stays there |
| "take a screenshot", "paste the screenshot" | The newest screenshot is pasted, and what you had copied comes back |
| "click Add images, upload the screenshot" | The file picker opens, picks it and closes. Over 5 MB, a JPEG copy goes up |

### Music and video

| Say | What should happen |
|---|---|
| "play Florida on Apple Music" (in your library) | It plays |
| "play Bohemian Rhapsody in Music" (not in it) | The first song Apple Music finds plays |
| "pause the video" on a playing YouTube video, then again | It pauses; then "Already paused", and nothing is pressed |
| "pause" with Spotify playing and no video on screen | Spotify pauses |

### Hands-free

| Do | What should happen |
|---|---|
| Say "Pilot", wait for the voice line, say "open Chrome, new tab, search for Docker networking", go quiet | The line follows your voice, holds while Wispr writes, turns into the sentence, and fills in |
| Say "Pilot" and nothing else | After 6 s it says Wispr didn't send anything. Nothing runs |
| "Pilot", "dictate", then talk | Wispr types it. It stops after 2 s of quiet |
| Say "No Hands Pilot" in a sentence | Nothing |
| Hold Wispr's key and say "Pilot, scroll down" | It scrolls once |
| "Pilot", "stop listening" | The microphone turns off |

### The tongue

| Do | What should happen |
|---|---|
| Use a MacBook with a notch, then an external display | It hangs from the notch, or from the middle of the top edge, on the screen you're typing on |
| Any command in a full-screen app | It shows over it, and never takes a click or the keyboard |
| Turn on Reduce Motion, then VoiceOver | It changes without moving; results are read out |
