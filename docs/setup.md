# Setup and troubleshooting

[The README](../README.md#install) has the short version. Pilot's own setup window walks you through the same steps, and
you can open it again from Settings.

## What Pilot asks for, and why

| Permission | Needed for | When |
|---|---|---|
| Accessibility | Seeing Wispr Flow's ⌘V, pressing keys, and clicking buttons by name | Always |
| Microphone | Hearing its own name, and when you go quiet | Only if you turn on **Listen for "Pilot"** |
| Speech Recognition | Picking the name out of the sound, on your Mac | Same |
| Automation: Music | Playing a song from your library | The first time you say "play … on Apple Music" |
| Your Desktop folder | "Paste the screenshot" and "upload the screenshot" | The first time you say one |

Without Automation, "play X" still works through Apple Music's own search.

In Wispr Flow, add **Pilot** to the Dictionary, so it's never written as "Pilate".

## If something doesn't work

| What happens | What to do |
|---|---|
| Pilot says Accessibility is off, and you turned it on | Quit Pilot from its menu and open it again. If it still says so, remove Pilot from the list with the minus button and add it again, or also allow it under **Input Monitoring** |
| Your command is typed into the text box | Check that it begins with "Pilot". Then look at `debug.log` (Settings, **Show in Finder**): each paste has a line that says what Pilot did with it |
| No `Cmd+V seen` lines at all | Wispr put the text in another way in that app. The command bar (⌃⌥P) works there |
| Nothing happens in Terminal | Terminal's **Secure Keyboard Entry** hides Wispr's ⌘V. Pilot then reads the text from the clipboard and erases it from the prompt, so you see it for about half a second |
| "Didn't catch this" | Say it another way, say "teach that: …" with words it knows, or add a phrase to `commands/commands.json` |
| "Couldn't find … on screen" | Say "show numbers", then "click" and the number |
| Hands-free misses the first word | Wait for the voice line: Wispr's microphone needs about 0.4 s after Pilot hears its name |
| Two copies of a command run | You're holding Wispr's key *and* listening is on, and `debug.log` doesn't say `with fn held`. Turn listening off and open an issue |

`debug.log` starts over at 1 MB and keeps one old file.

## Changing the commands

`commands/commands.json` has every phrase, the synonyms, the small words it skips, the app names and the websites. Edit it
(Settings, **Edit**) and the next command uses it. If the file has a mistake, Pilot says where. A shortcut marked `"TODO"`
isn't set up yet, and Pilot says so instead of guessing a key.

Phrases you teach by voice go in `commands/learned.json`, in the same shape as the macros.

## Building

```
app/build.sh                  # build, sign, install to ~/Applications, open
app/build.sh --no-install     # only build app/build/Pilot.app
app/build.sh --ad-hoc         # sign without the certificate; macOS then forgets the permission on every rebuild
```
