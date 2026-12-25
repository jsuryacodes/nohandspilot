import { useState, type CSSProperties } from 'react';
import { config } from '../brain/site';
import { GITHUB_URL } from '../config';
import { count, type Stats } from '../stats';

const pct = (part: number, whole: number) => Math.round((part / whole) * 100);

const rate = (d: Stats['days'][number]) => pct(d.ok, d.commands);

/** My own usage log from the four days of the challenge. Counts and timings only. */
export function Numbers({ stats: s }: { stats?: Stats }) {
  return (
    <section id="numbers" aria-labelledby="numbers-title" className="bg-paper">
      <div className="mx-auto max-w-[1432px] px-5 py-20 md:px-14 md:py-28">
        <h2 id="numbers-title" className="loud max-w-[17ch] text-loud-1 text-balance">
          {s ? <>{count(s.commands)} commands in four days</> : 'Four days of commands'}
        </h2>
        {s && (
          <>
            <p className="mt-6 max-w-[68ch] text-lead">
              That’s everything I said to Pilot during the challenge, 28 to 31 October 2026, on my
              own Mac. {count(s.ok)} ran and {count(s.failed)} didn’t: mostly words it hadn’t been
              taught, or a button it couldn’t find. On the first day {rate(s.days[0])}% ran; on the
              last, {rate(s.days[s.days.length - 1])}%.
              {s.sample && ' (Sample data.)'}
            </p>
            <div className="mt-14 grid gap-x-16 gap-y-16 lg:grid-cols-[minmax(0,1.25fr)_minmax(0,1fr)]">
              <Speed s={s} />
              <Loudest s={s} />
            </div>
            <Wispr s={s} />
          </>
        )}
      </div>
    </section>
  );
}

/** How long it took to decide, on a scale that doubles: solid for commands that ran, open for ones that didn't. */
function Speed({ s }: { s: Stats }) {
  const [at, setAt] = useState<number>();
  const max = Math.max(...s.histogram.map((b) => b.ran + b.missed));
  const label = (b: Stats['histogram'][number]) =>
    b.from === 0 ? `under ${b.to} ms` : `${b.from} to ${b.to} ms`;
  const b = at === undefined ? undefined : s.histogram[at];
  return (
    <figure>
      <h3 className="loud text-loud-2">Deciding takes a millisecond</h3>
      <p className="mt-3 max-w-[56ch] text-body">
        Median {s.ranMs.median.toFixed(1)} ms from having the text to knowing what to do, for the
        commands that ran, and 95% took under {s.ranMs.p95} ms. Misses are slower, because Pilot
        also searches the menus of the app in front. That was the version that won; the matcher has
        become faster since.
      </p>
      <div
        role="img"
        aria-label={`Match times of ${s.commands} commands. ${s.histogram
          .map((x) => `${label(x)}: ${x.ran} ran, ${x.missed} didn’t.`)
          .join(' ')}`}
        className="mt-8 flex h-[260px] items-end gap-[3px] border-b-[2.5px] border-ink"
        onPointerLeave={() => setAt(undefined)}
      >
        {s.histogram.map((x, i) => (
          <div
            key={x.from}
            onPointerEnter={() => setAt(i)}
            className="flex h-full flex-1 flex-col justify-end"
          >
            <span className="pb-1 text-center text-tiny font-semibold tabular-nums">
              {x.ran + x.missed}
            </span>
            <span
              className="block border-[2.5px] border-b-0 border-ink"
              style={{ height: `${(x.missed / max) * 82}%`, borderRadius: '5px 5px 0 0' }}
            />
            <span className="block bg-ink" style={{ height: `${(x.ran / max) * 82}%` }} />
          </div>
        ))}
      </div>
      <div aria-hidden className="flex gap-[3px] pt-1.5 text-tiny tabular-nums">
        {s.histogram.map((x) => (
          <span key={x.from} className="flex-1 text-left">
            {x.from}
          </span>
        ))}
      </div>
      <figcaption className="mt-2 flex flex-wrap gap-x-6 gap-y-1 text-small">
        <span className="flex items-center gap-2">
          <span aria-hidden className="size-3.5 rounded-[3px] bg-ink" /> ran
        </span>
        <span className="flex items-center gap-2">
          <span aria-hidden className="size-3.5 rounded-[3px] border-[2.5px] border-ink" /> didn’t
        </span>
        <span className="text-text-2">
          {b
            ? `${label(b)}: ${b.ran} ran, ${b.missed} didn’t`
            : 'match time in milliseconds, log scale'}
        </span>
      </figcaption>
      <p className="mt-4 text-small">
        <a
          href={`${GITHUB_URL}/blob/main/docs/benchmark.md`}
          className="underline underline-offset-4"
        >
          How it’s measured
        </a>
      </p>
    </figure>
  );
}

/** The ten things I said most. The more often, the louder it's set. */
function Loudest({ s }: { s: Stats }) {
  const most = s.top[0].count;
  const phrase = (id: string) =>
    (config.commands.find((c) => c.id === id)?.phrases[0] ?? id).replace(/\s*\{\w+\}/g, '');
  return (
    <div>
      <h3 className="loud text-loud-2">What I said most</h3>
      <ol className="mt-6 flex flex-wrap items-baseline gap-x-5 gap-y-2">
        {s.top.map((t) => {
          const v = Math.sqrt(t.count / most); // 1 for the most said
          const style: CSSProperties = {
            fontSize: `${1.15 + v * 3.1}rem`,
            fontWeight: Math.round(160 + v * 740),
            fontVariationSettings: `'FLAR' ${Math.round(v * 100)}, 'VOLM' ${Math.round(v * 100)}`,
          };
          return (
            <li
              key={t.id}
              className="whitespace-nowrap leading-none tracking-[-0.015em]"
              style={style}
            >
              {phrase(t.id)}
              <sup className="ml-1 align-super text-[0.875rem] font-semibold tracking-normal [font-variation-settings:'FLAR'_0,'VOLM'_0]">
                {t.count}
              </sup>
            </li>
          );
        })}
      </ol>
    </div>
  );
}

function Wispr({ s }: { s: Stats }) {
  return (
    <div className="mt-20 border-t-[2.5px] border-ink pt-8">
      <h3 className="loud text-loud-1">87,712 words dictated</h3>
      <p className="mt-5 max-w-[68ch] text-lead">
        That’s my count in Wispr Flow by the end of the challenge, at 97 words a minute. The specs,
        prompts and commits for this project are in there. Wispr also wrote{' '}
        {pct(s.sources.wispr ?? 0, s.commands)}% of the commands above; the rest are from the first
        days, when Pilot still ran what Apple’s recognizer heard.
      </p>
    </div>
  );
}
