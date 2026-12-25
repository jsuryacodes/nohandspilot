// Pilot's own two windows: how to set it up, and "What can I say?"
import { useState } from 'react';
import { SETUP } from '../../setup';
import { HELP } from '../files';
import { useScrollTo } from '../Window';
import { Hit, type Ctx } from './kit';

export function PilotBody({ d, press }: Ctx) {
  const ref = useScrollTo(d.scroll.NoHandsPilot ?? 0);
  return (
    <div ref={ref} tabIndex={-1} className="h-full overflow-auto p-5 @lg:p-7">
      <p className="loud text-[34px] leading-none tracking-[-0.02em]">No Hands Pilot</p>
      <p className="mt-2 max-w-[46ch] text-[16px]">
        Say “Pilot, …” with Wispr Flow and your Mac does it. A menu-bar app for macOS 13 or later.
      </p>
      <div className="mt-5 flex flex-wrap gap-2.5">
        <Hit
          w="NoHandsPilot"
          k="download"
          press={press}
          className="tongue-button bg-ink px-5 pb-3 pt-2.5 text-[16px] font-bold text-paper"
        >
          Download for Mac
        </Hit>
        <Hit
          w="NoHandsPilot"
          k="github"
          press={press}
          className="tongue-button border-2 border-ink px-5 pb-3 pt-2.5 text-[16px] font-bold hover:bg-hush"
        >
          View on GitHub
        </Hit>
      </div>
      <p className="mt-7 text-[19px] font-bold">Setting it up takes about ten minutes</p>
      <ol className="mt-3 space-y-3 text-[15px]">
        {SETUP.map((s, i) => (
          <li key={s.title} className="grid grid-cols-[28px_1fr] gap-2">
            <span className="loud text-[19px] leading-snug">{i + 1}</span>
            <span>
              <b>{s.title}.</b> {s.text}
            </span>
          </li>
        ))}
      </ol>
      <Hit
        w="NoHandsPilot"
        k="source"
        press={press}
        className="mt-6 text-[16px] font-bold underline underline-offset-4"
      >
        Build from source
      </Hit>
      {d.pilot.source && (
        <div className="mt-3 rounded-field border-2 border-ink p-4">
          <p>
            Needs macOS 13 or later and the Xcode Command Line Tools. Full Xcode isn’t required.
          </p>
          <pre className="mt-3 overflow-x-auto font-code text-[12px] leading-relaxed">{`git clone https://github.com/jsuryacodes/nohandspilot
cd nohandspilot
app/build.sh                    # builds, signs, installs to ~/Applications, opens it
cd app && swift run BrainCheck  # the matching self-checks`}</pre>
        </div>
      )}
    </div>
  );
}

/** Every phrase in commands.json, by app, with a filter. The ones without a blank run when you press them. */
export function HelpBody({ d, run }: Ctx) {
  const [query, setQuery] = useState('');
  const ref = useScrollTo(d.scroll.Help ?? 0);
  const q = query.trim().toLowerCase();
  const groups = HELP.map((g) => ({
    ...g,
    rows: g.rows.filter(
      (r) =>
        !q ||
        g.title.toLowerCase().includes(q) ||
        r.phrases.some((ph) => ph.toLowerCase().includes(q)),
    ),
  })).filter((g) => g.rows.length);
  return (
    <div className="flex h-full flex-col">
      <div className="border-b-2 border-ink p-3">
        <input
          type="search"
          value={query}
          onChange={(e) => setQuery(e.target.value)}
          placeholder="Search what you can say"
          aria-label="Search what you can say"
          className="w-full rounded-full border-2 border-ink bg-paper px-4 py-1.5 text-[15px] outline-none placeholder:text-text-2 focus:outline-2 focus:outline-ink"
        />
      </div>
      <div ref={ref} tabIndex={-1} className="min-h-0 flex-1 overflow-auto px-5 pb-6">
        {!groups.length && <p className="mt-5">Nothing you can say has “{query}” in it.</p>}
        {groups.map((g) => (
          <section key={g.title} className="mt-6">
            <p className="loud mb-2 text-[21px]">{g.title}</p>
            <ul className="divide-y-2 divide-hush">
              {g.rows.map((r, i) => (
                <li key={i} className="flex flex-wrap items-baseline gap-x-4 gap-y-1 py-2">
                  {r.phrases.map((ph, j) =>
                    ph.includes('{') ? (
                      <Blank key={ph} phrase={ph} main={j === 0} />
                    ) : (
                      <button
                        key={ph}
                        type="button"
                        onClick={() => run(ph)}
                        className={`rounded-[5px] text-left hover:underline ${j === 0 ? 'text-[16px] font-bold' : 'text-text-2'}`}
                      >
                        {ph.replace(/\bi\b/g, 'I')}
                      </button>
                    ),
                  )}
                  {r.note && <span className="text-[13px] text-text-2">({r.note})</span>}
                </li>
              ))}
            </ul>
          </section>
        ))}
      </div>
    </div>
  );
}

/** "open {app}" as a phrasebook prints it: open ____ */
export function Blank({ phrase, main }: { phrase: string; main: boolean }) {
  return (
    <span className={main ? 'text-[16px] font-bold' : 'text-text-2'}>
      {phrase.split(/(\{\w+\})/).map((s, i) =>
        s.startsWith('{') ? (
          <span
            key={i}
            className="inline-block border-b-2 border-current px-1.5 text-[0.86em] font-medium italic"
          >
            {SLOT[s.slice(1, -1)] ?? s.slice(1, -1)}
          </span>
        ) : (
          s
        ),
      )}
    </span>
  );
}
const SLOT: Record<string, string> = {
  n: 'number',
  query: 'anything',
  target: 'name or number',
  url: 'web address',
  site: 'website',
};
