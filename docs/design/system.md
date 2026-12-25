# Out loud: the design system

The Mac app and the website follow this page. [directions.md](directions.md) says why it looks like this.
In code the tokens live in `web/src/index.css` (website) and `app/Sources/Pilot/Theme.swift` (app).

## Four rules

1. **The sentence is the interface.** What you said stays on screen as the biggest thing, and it's what
   fills in as the work gets done. No separate toast, list or spinner.
2. **Weight is meaning.** A word Pilot used is loud. A word it skipped is quiet. The matcher decides which
   (`Readback.Word.used`), never the designer. Headlines are all loud. Two exceptions, each about talking: the
   story on the front page, and the list of what I said most, where louder means more often.
3. **The ground is the state.** Pink, mint or gold always means something. Nothing is coloured to look nice.
4. **One ink.** Everything that isn't a state is drawn in one ink on plain ground: windows, icons, charts, keys.

## Colour

| Token | Hex | Means |
|---|---|---|
| `tongue` | `#FF8FA6` | Pilot hears you, or has heard you |
| `tongue-light` | `#FFB3C2` | A part of the sentence waiting its turn |
| `mint` | `#5FE3B1` | Done |
| `gold` | `#FFC93D` | It needs you: missed, failed, or a permission is off |
| `throat` | `#2B0511` | The ink. Also the ground in dark mode |
| `throat-2` | `#3A0918` | A surface on dark ground |
| `stage` | `#FFDFE5` | Quiet ground in light mode |
| `enamel` | `#FFFFFF` | Paper: a surface on light ground |

In light mode the ink is `throat` on `stage` and `enamel`. In dark mode it's `tongue` on `throat` and `throat-2`,
with `#FFDFE5` for long text. On tongue, mint and gold the ink is always `throat`, in both modes. The lowest contrast
in use is 4.7:1 (`throat` at 70% on `tongue`).

Colour never works alone. Done also has a tick, missed is turned inside out with a wavy underline and says so, and
every state has a plain-language line.

## Type

One family, **Commissioner** (variable, OFL). Its FLAR and VOLM axes open the letters like a mouth as they get louder.

| Voice | Axes | For |
|---|---|---|
| Loud | wght 900, FLAR 100, VOLM 100 | Words Pilot used, headlines, button labels, numbers |
| Quiet | wght 200 (350 under 40 px), FLAR 0, VOLM 0 | Words it skipped |
| Talk | wght 400 to 500, FLAR 0, VOLM 0 | Everything you read |
| Label | wght 600 | Keys, small labels |

Tracking for the loud voice: −0.028em from 64 px, −0.02em from 32 px, −0.01em from 20 px, 0 below that.
Line height 0.98 for sentences on screen, 1.5 for reading. Code blocks use the system's own monospace.

Not used: all-caps labels, a small label above a heading, one highlighted word in a headline, arrows on links.

## The mark

A screen with its tongue out: an outline with a filled tongue hanging from its top edge (`Mark` in
`web/src/desktop/draw.tsx`; the app draws the same shape in the menu bar, where the tongue gets longer while it
listens). The app icon and favicon (`web/public/favicon.svg`) are the close-up: a dark mouth, the tongue, and the
sound wave from the first icon on it.

## The drawn Mac

On the website your commands act on a Mac drawn in one ink: outlines, hatching, solid shapes, and striped title
bars on the window in front, as the first Macs had. It's always real size. The Dock is at the side, so windows keep their
height. Pages in it are stand-ins, and say so.

## Shape

**The tongue:** square-ish at the top, round at the bottom, as if it hangs from something. It's the shape of the
readback, the parts of a sentence, buttons and number badges.

| Thing | Top corners | Bottom corners |
|---|---|---|
| Readback (hangs from the screen's top edge) | 0 | 44 |
| Part of a sentence | 14 | 34 |
| Button | 12 | 27 |
| Number badge | 4 | 10 |
| Key | 8 | 11, with a thicker bottom edge that goes flat when it's pressed |

Windows, menus and fields keep the corners the Mac gives them. Lines are 2 to 3 px in the ink colour. No shadows inside
a drawing, no blur, no gradients. Only something floating over other apps gets a shadow.

## The voice line

One brush stroke whose thickness is how loud you are, growing from left to right as you speak. When Wispr Flow's text
arrives, each word rises out of its stretch of the line. In the app it's the microphone's real level. On the website
it's your microphone's, or a level measured from macOS's own voice reading the example (`web/src/voice/lines.json`).

## States

| State | Ground | What moves | The line of text |
|---|---|---|---|
| Listening | tongue | the voice line, with your voice | Listening |
| Writing | tongue | the line holds still | Wispr Flow is writing it down |
| Heard | parts in tongue-light | words rise out of the line, the skipped ones thin | what it will do, under each part |
| Doing | mint fills the part, left to right | its keys press down | |
| Done | mint, with a tick | | Done in 0.4 s |
| Missed | gold. The missed part is the ink turned inside out (gold on throat, wavy underline); the others go thin, because nothing ran | | Nothing ran, and the closest thing it knows |
| Failed | gold. Parts already done stay mint, the failed one is inside out | | the reason, and what to say next |
| Only a real Mac can (website) | an outline, never filled | | On your Mac: what it does |
| Needs a permission | gold | | what to turn on, and where |

One-step commands that worked stay small: one line, 1.4 s. You say "scroll down" a lot.

## Motion

| Name | Time | For |
|---|---|---|
| press | 90 ms | a key going down |
| drop | 260 ms | the readback rolling out; 200 ms going back |
| rise | 240 ms, 30 ms apart | words coming out of the voice line |
| fill | 280 ms, or as long as the step takes | mint covering a part |

Ease out: `cubic-bezier(0.2, 0.8, 0.2, 1)`. Every movement shows cause and effect: voice, then words, then the
Mac. Nothing loops except the voice line while you speak. With Reduce Motion on, states change without moving.

## Words

- Say what happened and what to say next: "Couldn't find "sign in" on screen. Say "show numbers" to pick it."
- Buttons say what they do: "Try it here", "Get it for Mac", "Allow Accessibility".
- On the website, first person, from the maker. No "we", no invented praise, no number without its source.
- Not ours to use: Wispr's, Apple's or Google's logos. Product names are plain text.
