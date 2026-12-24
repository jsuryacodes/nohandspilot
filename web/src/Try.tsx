import { useEffect, useState } from 'react';
import { APPS } from './brain/site';
import { RELEASES_URL } from './config';
import { Mark } from './desktop/draw';
import { Stage } from './desktop/Stage';
import { useMac } from './desktop/useMac';
import { useSmoothHeight } from './hooks';
import { ThemeSwitch } from './ThemeSwitch';
import { GROUND, Talk, toneOf } from './voice/Talk';

/** A link can bring a command with it: /try?say=open+chrome,+new+tab */
const asked = new URLSearchParams(location.search).get('say')?.slice(0, 300);
const SHOW = ['can you open Chrome, new tab, and search for Docker networking'];

/** /try: the page is the Mac's screen. The tongue hangs from its menu bar, and the windows are under it. */
export function Try() {
  const mac = useMac({ show: asked ? [] : SHOW, pace: 2.1 });
  const { watch, run } = mac;
  useEffect(() => {
    watch(true);
    if (asked) void run(asked);
  }, [watch, run]);
  const tone = toneOf(mac.told);
  const [outer, inner] = useSmoothHeight();
  return (
    <main className="flex min-h-dvh flex-col lg:h-dvh">
      <h1 className="sr-only">Try No Hands Pilot in your browser</h1>
      <MenuBar front={mac.desk.front} />
      <section
        ref={outer}
        aria-label="Talk to this Mac"
        className={`on-state tongue-big relative z-10 shrink-0 overflow-clip transition-[height,background-color] duration-300 ${GROUND[tone]}`}
      >
        <div ref={inner} className="@container mx-auto max-w-[1432px] px-5 pb-6 pt-5 md:px-14">
          <Talk
            mac={mac}
            tight
            empty={
              <p className="loud py-1 text-[clamp(2.5rem,min(5.6cqw,9dvh),5.25rem)] leading-none tracking-[-0.028em]">
                <span className="quiet">Say something to</span> this Mac
              </p>
            }
          />
        </div>
      </section>
      <Stage mac={mac} className="@container-[size] min-h-[520px] flex-1 lg:min-h-0" />
    </main>
  );
}

function MenuBar({ front }: { front: (typeof APPS)[number] }) {
  return (
    <header className="flex h-11 shrink-0 items-center gap-5 border-b-[2.5px] border-ink bg-paper px-4 text-[15px]">
      <a href="/" className="loud flex items-center gap-2.5 whitespace-nowrap">
        <Mark className="h-5" />
        No Hands Pilot
      </a>
      <span aria-hidden className="hidden items-center gap-5 md:flex">
        <b>{front === 'NoHandsPilot' ? 'Pilot' : front}</b>
        {['File', 'Edit', 'View', 'Window'].map((m) => (
          <span key={m}>{m}</span>
        ))}
      </span>
      <span className="flex-1" />
      <a
        href={RELEASES_URL}
        className="hidden whitespace-nowrap font-semibold underline-offset-4 hover:underline sm:block"
      >
        Get it for Mac
      </a>
      <ThemeSwitch />
      <Clock />
    </header>
  );
}

function Clock() {
  const [now, setNow] = useState(() => new Date());
  useEffect(() => {
    const t = setInterval(() => setNow(new Date()), 15_000);
    return () => clearInterval(t);
  }, []);
  return (
    <span className="hidden tabular-nums lg:block">
      {now.toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' })}
    </span>
  );
}
