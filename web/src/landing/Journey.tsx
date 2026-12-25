// One sentence, taken apart: the same parts lined up from your voice to the keys that get pressed. All of it is the real
// Brain at work on the real commands.json; the voice is measured (src/voice/line.ts).
import { Fragment, useMemo, useState, type ReactNode } from 'react';
import { brain, msLabel, plan as timed } from '../brain/site';
import { hands } from '../brain/readback';
import { align, brush, lineFor, STEP, stroke, thin } from '../voice/line';
import { HandView } from '../voice/Sentence';
import { pattern } from './match';
import { JOURNEYS } from './said';

export function Journey({ runMs }: { runMs?: number }) {
  const [text, setText] = useState(JOURNEYS[0]);
  const { parts, steps, line, spans, ms } = useMemo(() => {
    const { plan, ms } = timed(text, 'Finder');
    const parts = brain.readback(text, plan);
    const line = lineFor(text)!;
    return {
      parts,
      steps: plan.kind === 'run' ? plan.steps : [],
      line,
      spans: align(line, parts),
      ms,
    };
  }, [text]);

  /** The words as Wispr Flow writes them, commas and all, for one part. */
  const written = (i: number) => {
    const [from, to] = [spans[i][0].from, spans[i][spans[i].length - 1].to];
    return line.words
      .filter((w) => w.from >= from - 0.001 && w.to <= to + 0.05 && w.from < to)
      .map((w) => w.text)
      .join(' ')
      .replace(' .', '.');
  };
  const voice = (i: number) => {
    const [from, to] = [spans[i][0].from, spans[i][spans[i].length - 1].to];
    const level = line.level.slice(Math.floor(from / STEP), Math.ceil(to / STEP));
    return { path: stroke(brush(thin(level, 60)), 600, 60, 3), seconds: to - from };
  };

  const rows: { who: string; what: ReactNode; cell: (i: number) => ReactNode }[] = [
    {
      who: 'You say it',
      what: `${line.seconds.toFixed(1)} seconds of talking`,
      cell: (i) => {
        const { path, seconds } = voice(i);
        return (
          <svg
            viewBox="0 0 600 60"
            preserveAspectRatio="none"
            aria-hidden
            className="h-14 max-w-full fill-ink"
            style={{ width: `${seconds * 11}rem` }} // the same scale for every part: longer is longer
          >
            <path d={path} />
          </svg>
        );
      },
    },
    {
      who: 'Wispr Flow writes it',
      what: 'and pastes it, 0.4 seconds after you stop: the median of 2,598 of my dictations',
      cell: (i) => (
        <span className="text-[1.25rem] leading-snug">
          {i === 0 && '“Pilot, '}
          {written(i)}
          {i === parts.length - 1 && '”'}
        </span>
      ),
    },
    {
      who: 'Pilot keeps what counts',
      what: 'It splits the sentence, and drops the small words',
      cell: (i) => (
        <span className="text-[clamp(1.625rem,2.35vw,2.125rem)] leading-[1.02] tracking-[-0.02em]">
          {parts[i].words.map((w, j) => (
            <Fragment key={j}>
              {j > 0 && ' '}
              <span className={w.used ? 'loud' : 'quiet'}>{w.text}</span>
            </Fragment>
          ))}
        </span>
      ),
    },
    {
      who: 'It finds the command',
      what: `in commands.json. ${msLabel(ms)} just now, in this page`,
      cell: (i) => (
        <span className="text-[1.25rem] leading-snug">
          {pattern(steps.slice(...parts[i].steps), parts[i].words.map((w) => w.text).join(' ')).map(
            (s, j) =>
              s.slot ? (
                <b key={j} className="border-b-[3px] border-ink px-1">
                  {s.text}
                </b>
              ) : (
                <Fragment key={j}>{s.text}</Fragment>
              ),
          )}
        </span>
      ),
    },
    {
      who: 'Its hands do it',
      what: runMs ? `Median ${runMs} ms from text to done, in my log` : '',
      cell: (i) => (
        <span className="flex flex-wrap items-center gap-x-2.5 gap-y-1.5 font-semibold">
          {steps
            .slice(...parts[i].steps)
            .flatMap(hands)
            .map((h, j) => (
              <HandView key={j} hand={h} />
            ))}
        </span>
      ),
    },
  ];
  return (
    <section id="how" aria-labelledby="how-title" className="bg-paper">
      <div className="mx-auto max-w-[1432px] px-5 py-20 md:px-14 md:py-28">
        <h2 id="how-title" className="loud max-w-[14ch] text-loud-1 text-balance">
          From your mouth to your Mac
        </h2>
        <p className="mt-6 max-w-[62ch] text-lead">
          Wispr Flow is the ears. Pilot takes the text it writes and turns it into keys and clicks,
          by rules you can read. No AI, no API keys. Take a sentence apart:
        </p>
        <div
          role="group"
          aria-label="Sentences to take apart"
          className="mt-7 flex flex-wrap gap-2.5"
        >
          {JOURNEYS.map((j) => (
            <button
              key={j}
              type="button"
              aria-pressed={j === text}
              onClick={() => setText(j)}
              className={`tongue-button border-[2.5px] border-ink px-5 pb-3.5 pt-2.5 text-left font-semibold ${j === text ? 'bg-ink text-paper' : 'hover:bg-hush'}`}
            >
              {j}
            </button>
          ))}
        </div>
        <ol
          className="mt-12 md:grid md:gap-x-7 lg:gap-x-10"
          style={{ gridTemplateColumns: `minmax(150px, 210px) repeat(${parts.length}, auto)` }}
        >
          {rows.map((r) => (
            <li
              key={r.who}
              className="border-t-[2.5px] border-ink py-5 md:col-span-full md:grid md:grid-cols-subgrid md:items-center md:py-6"
            >
              <div>
                <h3 className="text-body font-bold leading-tight">{r.who}</h3>
                <p className="mt-1 text-small text-text-2">{r.what}</p>
              </div>
              {parts.map((_, i) => (
                <div key={i} className="mt-3 md:mt-0">
                  {r.cell(i)}
                </div>
              ))}
            </li>
          ))}
        </ol>
      </div>
    </section>
  );
}
