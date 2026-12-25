// Where you talk to the Mac: what it heard, big, and one line to type, paste or speak into. Shared by the landing page
// and /try.
import { useCallback, useEffect, useRef, useState, type ReactNode } from 'react';
import { Glyph, Icon } from '../desktop/draw';
import type { Mac, Told } from '../desktop/useMac';
import { brush, stroke, thin } from './line';
import { curly, Sentence } from './Sentence';
import { useMic } from './useMic';

/** Suggestions, in order: each one sets up the next. "pause the video" comes after "click 3", because "play … on
 *  YouTube" opens the search results (as on a Mac), and the video only plays once you click one. */
export const TRY = [
  'open Chrome',
  'can you open a new tab, please',
  'open Chrome, new tab, search for jazz',
  'play lofi beats on YouTube',
  'show numbers',
  'click 3',
  'pause the video',
  'ask Claude what is jazz',
  'switch back',
  'study mode',
  'open blorp',
  'what can I say?',
];
const bare = (s: string) => s.toLowerCase().replace(/[^a-z0-9 ]/g, '');

export type Tone = 'tongue' | 'mint' | 'gold';
/** The ground's colour is the state: it hears you, it's done, or it needs you. */
export const toneOf = (told?: Told): Tone =>
  told?.phase === 'done' && told.results.every((r) => r.kind !== 'mac')
    ? 'mint'
    : told?.phase === 'missed' || told?.phase === 'failed'
      ? 'gold'
      : 'tongue';
export const GROUND: Record<Tone, string> = {
  tongue: 'bg-tongue',
  mint: 'bg-mint',
  gold: 'bg-gold',
};

function Status({ told, listening }: { told?: Told; listening: boolean }) {
  if (listening) return 'Listening. Pause when you’re done.';
  switch (told?.phase) {
    case 'speaking':
      return 'Listening';
    case 'writing':
      return 'Wispr Flow is writing it down';
    case 'draft':
      return told.steps.length ? 'Press Return and it does this' : 'Keep going';
    case 'doing':
      return 'Doing it';
    case 'done':
      if (!told.results.length) return curly(told.outcome);
      return told.results.some((r) => r.kind === 'mac')
        ? told.results.some((r) => r.kind === 'done')
          ? 'The outlined part needs a real Mac'
          : 'That needs a real Mac, so nothing happened here'
        : 'Done. What next?';
    case 'missed':
      return <Missed told={told} />;
    case 'failed':
      return curly(told.outcome);
    default:
      return 'Type it, press the microphone, or hold your Wispr Flow key';
  }
}
const Missed = ({ told }: { told: Told }) => {
  const tip = /Try "([^"]+)"/.exec(told.outcome)?.[1];
  return (
    <>
      Nothing ran: Pilot does all of a sentence or none of it.
      {tip && <> The closest thing it knows is “{tip.replace(/\{\w+\}/g, '…')}”.</>}
    </>
  );
};

export function Talk({
  mac,
  lead,
  empty,
  roomy = false,
  tight = false,
}: {
  mac: Mac;
  lead?: string; // "Pilot," in front of the sentence
  empty: ReactNode; // what the big line says before anything has been said
  roomy?: boolean; // keep room for two lines, so the page under it stays put
  tight?: boolean; // leave more of the screen to the Mac
}) {
  const { told, draft, setDraft, run, playing, takeOver } = mac;
  const [next, setNext] = useState(0);
  const input = useRef<HTMLInputElement>(null);
  const paste = useRef(0);
  const mic = useMic(setDraft, run);
  useEffect(() => () => window.clearTimeout(paste.current), []);

  // "/" starts typing a command, from anywhere on the page
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.key !== '/' || e.metaKey || e.ctrlKey) return;
      if ((e.target as HTMLElement).closest('input, textarea, [contenteditable]')) return;
      e.preventDefault();
      input.current?.focus();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, []);

  const go = useCallback(
    (text: string) => {
      window.clearTimeout(paste.current);
      const asked = TRY.findIndex((t) => bare(t) === bare(text));
      if (asked >= 0) setNext((asked + 1) % TRY.length); // the suggestions move on past what you just did
      void run(text);
    },
    [run],
  );
  const change = (text: string) => {
    window.clearTimeout(paste.current);
    // Typing adds a letter at a time; Wispr Flow pastes the whole phrase. That runs by itself, as in Pilot's own bar.
    if (text.length - draft.length >= 4) paste.current = window.setTimeout(() => go(text), 400);
    setDraft(text);
  };

  return (
    <div>
      <div
        className={roomy ? 'min-h-[20.5rem] md:min-h-[calc(2.4*min(5.2cqw,8.4dvh,5rem)+92px)]' : ''}
      >
        {told ? (
          <Sentence said={told} lead={lead} tight={tight} />
        ) : mic.on ? (
          <LiveLine level={mic.level} />
        ) : (
          !playing && empty
        )}
      </div>
      <div className="mt-4 grid gap-x-12 gap-y-3 lg:grid-cols-[minmax(0,760px)_minmax(0,1fr)] lg:items-end">
        <div>
          <div className="flex items-baseline justify-between gap-4">
            <p
              // the show plays by itself, so it isn't read out; what you asked for is
              aria-live={playing ? 'off' : 'polite'}
              className="min-h-6 text-body font-semibold"
            >
              <Status told={told} listening={mic.on} />
              {told?.phase === 'done' && told.results.length > 0 && (
                <span className="sr-only">: {curly(told.outcome)}</span>
              )}
            </p>
            {playing && (
              <button
                type="button"
                onClick={takeOver}
                className="shrink-0 rounded-[4px] underline underline-offset-4 hover:decoration-2"
              >
                Stop the demo
              </button>
            )}
          </div>
          <form
            onSubmit={(e) => {
              e.preventDefault();
              go(draft);
            }}
            className="mt-2 flex items-stretch gap-2"
          >
            <button
              type="button"
              onClick={mic.toggle}
              aria-pressed={mic.on}
              aria-label={
                mic.on ? 'Stop listening' : 'Speak, with your browser’s speech recognition'
              }
              title={mic.on ? 'Stop listening' : 'Speak'}
              className={`tongue-button grid w-14 shrink-0 place-items-center border-[2.5px] border-throat ${mic.on ? 'bg-throat text-tongue' : 'hover:bg-hush'}`}
            >
              <Icon d={Glyph.mic} className="size-6" />
            </button>
            <label className="min-w-0 flex-1">
              <span className="sr-only">Command for Pilot</span>
              <input
                ref={input}
                name="command"
                value={draft}
                onChange={(e) => change(e.target.value)}
                onFocus={takeOver}
                onKeyDown={(e) => e.key === 'Escape' && setDraft('')}
                placeholder="open Chrome, new tab…"
                spellCheck={false}
                autoComplete="off"
                autoCapitalize="off"
                enterKeyHint="go"
                className="tongue-button h-14 w-full border-[2.5px] border-throat bg-enamel/55 px-5 text-[1.1875rem] font-semibold text-throat placeholder:font-medium placeholder:text-throat/70 focus:bg-enamel focus-visible:outline-3 focus-visible:outline-offset-2 focus-visible:outline-throat"
              />
            </label>
            <button
              type="submit"
              className="loud tongue-button hidden shrink-0 bg-throat px-6 pb-1 text-[1.1875rem] text-enamel hover:bg-throat-2 sm:block"
            >
              Do it
            </button>
          </form>
          {mic.problem && (
            <p role="alert" className="mt-2 font-semibold">
              {mic.problem}
            </p>
          )}
        </div>
        <div className="flex flex-wrap items-baseline gap-x-4 gap-y-0.5 leading-snug">
          <span aria-hidden>Try</span>
          <ul aria-label="Try saying" className="contents lg:block">
            {[0, 1, 2].map((k) => {
              const text = TRY[(next + k) % TRY.length];
              return (
                <li key={text} className={k === 2 ? 'hidden sm:block' : ''}>
                  <button
                    type="button"
                    onClick={() => go(text)}
                    className="rounded-[4px] py-1 text-left font-bold underline decoration-2 underline-offset-4 hover:decoration-4"
                  >
                    {text}
                  </button>
                </li>
              );
            })}
          </ul>
        </div>
      </div>
    </div>
  );
}

/** Your voice, before there are words: the line grows with your microphone's level. */
function LiveLine({ level }: { level: React.RefObject<number[]> }) {
  const path = useRef<SVGPathElement>(null);
  useEffect(() => {
    let frame = 0;
    const draw = () => {
      const l = level.current;
      const width = Math.min(1000, 40 + l.length * 9); // 180 px a second, then it squeezes to fit
      path.current?.setAttribute('d', stroke(brush(thin(l, 160)), width, 100, 5));
      frame = requestAnimationFrame(draw);
    };
    draw();
    return () => cancelAnimationFrame(frame);
  }, [level]);
  return (
    <svg viewBox="0 0 1000 100" aria-hidden className="block w-full fill-current">
      <path ref={path} />
    </svg>
  );
}
