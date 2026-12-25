// The sentence you said, as the interface: heavy words are the ones Pilot used, and each part fills with mint as the
// Mac does it. The same object shows a voice, a draft, a command running, and a miss. (docs/design/system.md)
import type { CSSProperties } from 'react';
import type { Step } from '../brain/brain';
import { hands, type Hand, type Part } from '../brain/readback';
import { align, brush, STEP, stroke, thin, type Line } from './line';

export interface Result {
  kind: 'done' | 'mac' | 'error'; // done here, only possible on a real Mac, or failed the way Pilot reports it
  note?: string; // what it says it did, when that's more than the plan ("Clicked “Sign in”")
  link?: string;
}
export type Phase =
  | 'speaking' // you're talking: the voice line grows
  | 'writing' // Wispr Flow is turning it into text
  | 'draft' // typed, not run yet: what it would do
  | 'doing'
  | 'done'
  | 'missed'
  | 'failed';
export interface Said {
  parts: Part[];
  steps: Step[];
  phase: Phase;
  results: Result[]; // one for each step that has finished; the next one is being done
  voice?: { line: Line; at: number }; // how far into a measured line we are, in seconds
}

type PartState =
  'spoken' | 'idle' | 'draft' | 'next' | 'doing' | 'done' | 'mac' | 'missed' | 'failed';

function stateOf(said: Said, p: Part): PartState {
  const { phase, results } = said;
  if (phase === 'speaking' || phase === 'writing') return 'spoken';
  if (phase === 'missed') return p.missed ? 'missed' : 'idle';
  const [from, to] = p.steps;
  if (phase === 'draft') return 'draft';
  if (from === to) return 'idle';
  const mine = results.slice(from, to);
  if (mine.some((r) => r.kind === 'error')) return 'failed';
  if (mine.length === to - from) return mine.some((r) => r.kind === 'mac') ? 'mac' : 'done';
  return phase === 'doing' && results.length >= from ? 'doing' : 'next';
}

/** How big the sentence can be: a long one steps down so it stays on screen. */
const sizeOf = (parts: Part[]) => {
  const n = parts.reduce((sum, p) => sum + p.words.reduce((k, w) => k + w.text.length + 1, 0), 0);
  return n > 130 ? 's' : n > 62 ? 'm' : 'l';
};

export function Sentence({ said, lead, tight }: { said: Said; lead?: string; tight?: boolean }) {
  const { parts, steps, phase, voice, results } = said;
  const spoken = voice && align(voice.line, parts);
  const talking = phase === 'speaking' || phase === 'writing';
  // words rise one after another, so each knows how many come before its part
  const before = parts.map((_, i) => parts.slice(0, i).reduce((n, p) => n + p.words.length, 1));
  return (
    <div className="say" data-tight={tight || undefined} translate="no">
      <p className="say-words" data-size={sizeOf(parts)}>
        {lead && (
          <span className="loud self-start py-[0.09em] pl-[0.22em]">
            <VoiceWord
              text={lead}
              loud
              line={voice?.line}
              talking={talking}
              at={voice?.at}
              span={voice && first(voice.line)}
              order={0}
            />
          </span>
        )}
        {parts.map((p, i) => {
          const state = stateOf(said, p);
          return (
            <span key={i} className="part" data-state={state}>
              <span className="block">
                {p.words.map((w, j) => (
                  <span key={j}>
                    {j > 0 && ' '}
                    <VoiceWord
                      text={w.text}
                      loud={w.used && !(phase === 'missed' && !p.missed)} // on a miss nothing else was used
                      line={voice?.line}
                      talking={talking}
                      at={voice?.at}
                      span={spoken?.[i][j]}
                      order={before[i] + j}
                    />
                  </span>
                ))}
              </span>
              <Hands
                state={state}
                steps={steps.slice(...p.steps)}
                results={results.slice(...p.steps)}
              />
            </span>
          );
        })}
      </p>
    </div>
  );
}

/** Pilot's own messages have straight quotes; on screen they're set properly. */
export const curly = (s: string) => s.replace(/"([^"]*)"/g, '“$1”').replace(/(\w)'(\w)/g, '$1’$2');

const first = (line: Line) => ({ from: line.words[0].from, to: line.words[0].to });

/** A word, or while it's being said, its stretch of the voice line: as wide as the word, as thick as it was loud. */
function VoiceWord({
  text,
  loud,
  line,
  talking,
  at = 0,
  span,
  order,
}: {
  text: string;
  loud: boolean;
  line?: Line;
  talking: boolean;
  at?: number;
  span?: { from: number; to: number };
  order: number;
}) {
  const cls = loud ? 'loud' : 'quiet';
  if (!line || !span) return <span className={cls}>{text}</span>;
  // only what's been said so far, so the end that's still growing is a brush tip and not a cut
  const to = Math.min(span.to, Math.max(span.from, at));
  const level = line.level.slice(Math.floor(span.from / STEP), Math.ceil(to / STEP));
  const width = text.length * 24;
  const drawn = (width * (to - span.from)) / (span.to - span.from);
  return (
    <span
      className={`word ${cls}`}
      data-spoken={talking || undefined}
      style={{ '--late': `${order * 26}ms` } as CSSProperties}
    >
      <span className="word-text">{text}</span>
      <svg
        aria-hidden
        className="word-voice"
        viewBox={`0 0 ${width} 40`}
        preserveAspectRatio="none"
      >
        {level.length > 1 && (
          <path
            d={stroke(brush(thin(level, Math.max(4, Math.round(drawn / 9)))), drawn, 40, 2.4)}
          />
        )}
      </svg>
    </span>
  );
}

export const Tick = ({ className = 'size-6' }: { className?: string }) => (
  <svg viewBox="0 0 26 26" aria-hidden className={`tick shrink-0 ${className}`}>
    <path
      d="M4 14l6.5 7L22 5"
      fill="none"
      stroke="currentColor"
      strokeWidth="4.4"
      strokeLinecap="round"
      strokeLinejoin="round"
    />
  </svg>
);

/** Under a part: what Pilot's hands do for it, or what came of it. */
function Hands({ state, steps, results }: { state: PartState; steps: Step[]; results: Result[] }) {
  if (state === 'spoken') return <span className="hands" aria-hidden />;
  if (state === 'missed') return <span className="hands">Didn’t catch this</span>;
  if (state === 'failed') return <span className="hands">Couldn’t do this</span>;
  const note = results.map((r) => r.note).filter(Boolean);
  const link = results.find((r) => r.link)?.link;
  const all = steps.flatMap(hands);
  const keysBefore = (j: number) =>
    all.slice(0, j).reduce((n, h) => n + (h.kind === 'keys' ? h.keys.length : 1), 0);
  return (
    <span className="hands">
      {state === 'done' && <Tick />}
      {state === 'done' && note.length ? (
        <span>{curly(note.join(', '))}</span>
      ) : (
        <>
          {state === 'mac' && <span>On your Mac:</span>}
          {all.map((h, j) => (
            <HandView key={j} hand={h} from={keysBefore(j)} />
          ))}
        </>
      )}
      {link && (
        <a href={link} target="_blank" rel="noreferrer" className="underline underline-offset-4">
          Open it
        </a>
      )}
    </span>
  );
}

/** `from`: how many presses come before it, so keys go down in order. */
export function HandView({ hand, from = 0 }: { hand: Hand; from?: number }) {
  switch (hand.kind) {
    case 'app':
      return <span>opens {hand.name}</span>;
    case 'keys':
      return (
        <span className="inline-flex items-center gap-1">
          {hand.keys.map((k, i) => (
            <kbd
              key={i}
              className="key"
              data-glyph={/^[A-Za-z0-9]/.test(k) ? undefined : ''}
              style={{ '--i': from + i } as CSSProperties}
            >
              {k}
            </kbd>
          ))}
          {hand.times > 1 && <span className="ml-0.5">{hand.times} times</span>}
        </span>
      );
    case 'types':
      return <span className="max-w-[24ch] truncate">types “{hand.text}”</span>;
    case 'does':
      return <span>{hand.text}</span>;
  }
}
