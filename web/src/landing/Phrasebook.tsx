import { useId, useState } from 'react';
import { config } from '../brain/site';
import { Blank } from '../desktop/apps/Pilot';

const APPS = ['Anywhere', ...new Set(config.commands.flatMap((c) => (c.app ? [c.app] : [])))];
const phrases = config.commands.reduce((n, c) => n + c.phrases.length, 0);
const SHORT: Record<string, string> = {
  'Google Chrome': 'Chrome',
  'Visual Studio Code': 'VS Code',
};

/** What you can say, straight from commands.json: one way to say each thing, the others on hover or focus. */
export function Phrasebook() {
  const [app, setApp] = useState(APPS[0]);
  const [all, setAll] = useState(false);
  const id = useId();
  const rows = config.commands.filter(
    (c) => (c.app ?? 'Anywhere') === app && !c.action.keys?.startsWith('TODO'),
  );
  const shown = all ? rows : rows.slice(0, 21);
  return (
    <section id="say" aria-labelledby="say-title">
      <div className="mx-auto max-w-[1432px] px-5 py-20 md:px-14 md:py-28">
        <h2 id="say-title" className="loud text-loud-1">
          What <span className="quiet">can</span> I say?
        </h2>
        <p className="mt-6 max-w-[60ch] text-lead">
          {config.commands.length} commands, {phrases} ways to say them, and any menu item of the
          app in front by its name. Join them with commas. Press one to try it.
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
            {shown.map((c) => (
              <li key={c.id} className="flex min-h-14 items-center border-b-2 border-ink/25 py-2">
                {c.phrases[0].includes('{') ? (
                  <span className="text-[1.1875rem]">
                    <Blank phrase={c.phrases[0]} main />
                  </span>
                ) : (
                  <a
                    href={`/try?say=${encodeURIComponent((c.app ? `open ${c.app}, ` : '') + c.phrases[0])}`}
                    className="text-[1.1875rem] font-bold underline-offset-4 hover:underline"
                  >
                    {c.phrases[0].replace(/\bi\b/g, 'I')}
                  </a>
                )}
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
