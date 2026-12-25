import { useId, useState } from 'react';
import { config } from '../brain/site';
import type { Stats } from '../stats';
import { phrases as phrasesFor } from './phrases';

const APPS = ['Anywhere', ...new Set(config.commands.flatMap((c) => (c.app ? [c.app] : [])))];
const ways = config.commands.reduce((n, c) => n + c.phrases.length, 0);
const SHORT: Record<string, string> = {
  'Google Chrome': 'Chrome',
  'Visual Studio Code': 'VS Code',
};

/** What you can say, straight from commands.json: one way to say each thing, with an example in its blanks. */
export function Phrasebook({ stats }: { stats?: Stats }) {
  const [app, setApp] = useState(APPS[0]);
  const [all, setAll] = useState(false);
  const id = useId();
  const rows = phrasesFor(
    app === APPS[0] ? undefined : app,
    stats?.top.map((t) => t.id),
  );
  const shown = all ? rows : rows.slice(0, 21);
  return (
    <section id="say" aria-labelledby="say-title">
      <div className="mx-auto max-w-[1432px] px-5 py-20 md:px-14 md:py-28">
        <h2 id="say-title" className="loud text-loud-1">
          What can I say?
        </h2>
        <p className="mt-6 max-w-[60ch] text-lead">
          {config.commands.length} commands, {ways} ways to say them, and any menu item of the app
          in front by its name. Join them with commas. The underlined words are examples: say your
          own. Press one to try it.
        </p>
        <div role="tablist" aria-label="Where" className="mt-9 flex flex-wrap gap-x-6 gap-y-2">
          {APPS.map((a) => (
            <button
              key={a}
              type="button"
              role="tab"
              id={`${id}-${a}`}
              aria-selected={a === app}
              aria-controls={`${id}-panel`}
              tabIndex={a === app ? 0 : -1}
              onClick={() => {
                setApp(a);
                setAll(false);
              }}
              onKeyDown={(e) => {
                const by = { ArrowRight: 1, ArrowLeft: -1 }[e.key];
                if (!by) return;
                const next = APPS[(APPS.indexOf(app) + by + APPS.length) % APPS.length];
                setApp(next);
                setAll(false);
                document.getElementById(`${id}-${next}`)?.focus();
              }}
              className={`rounded-[4px] pb-1 text-loud-3 ${a === app ? 'loud border-b-4 border-ink' : 'border-b-4 border-transparent font-medium hover:border-ink/40'}`}
            >
              {SHORT[a] ?? a}
            </button>
          ))}
        </div>
        <div id={`${id}-panel`} role="tabpanel" aria-labelledby={`${id}-${app}`} className="mt-7">
          <ul className="grid gap-x-12 border-t-[2.5px] border-ink sm:grid-cols-2 lg:grid-cols-3">
            {shown.map((p) => (
              <li key={p.id} className="flex min-h-14 items-center border-b-2 border-ink/25 py-2">
                <a
                  href={`/try?say=${encodeURIComponent(p.say)}`}
                  className="text-[1.1875rem] font-bold underline-offset-4 hover:underline"
                >
                  {p.words.map((w, i) =>
                    w.blank ? (
                      <span key={i} className="border-b-2 border-current px-1 font-medium italic">
                        {w.text}
                      </span>
                    ) : (
                      w.text
                    ),
                  )}
                </a>
              </li>
            ))}
          </ul>
          {rows.length > shown.length && (
            <button
              type="button"
              onClick={() => setAll(true)}
              className="tongue-button mt-7 border-[2.5px] border-ink px-5 pb-3.5 pt-2.5 font-semibold hover:bg-hush"
            >
              Show the other {rows.length - shown.length}
            </button>
          )}
        </div>
      </div>
    </section>
  );
}
