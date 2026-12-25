import { useEffect } from 'react';
import { GITHUB_URL } from '../config';
import { Mark } from '../desktop/draw';
import { Stage } from '../desktop/Stage';
import { useMac } from '../desktop/useMac';
import { useInView, useSmoothHeight } from '../hooks';
import { ThemeSwitch } from '../ThemeSwitch';
import { GROUND, Talk, toneOf } from '../voice/Talk';
import { SHOW } from './said';

const LINKS = [
  ['How it works', '#how'],
  ['What can I say?', '#say'],
  ['The numbers', '#numbers'],
  ['GitHub', GITHUB_URL],
];

/** The page opens on the thing itself: a sentence, said out loud, and a Mac doing it. */
export function Hero() {
  const mac = useMac({ show: SHOW, pace: 1.75 });
  const { watch } = mac;
  const [talk, seen] = useInView<HTMLDivElement>();
  const [outer, inner] = useSmoothHeight();
  useEffect(() => watch(seen), [watch, seen]);
  const { front } = mac.desk;
  return (
    <>
      <div
        ref={outer}
        className={`on-state tongue-big overflow-clip transition-[height,background-color] duration-300 ${GROUND[toneOf(mac.told)]}`}
      >
        <div ref={inner} className="@container mx-auto max-w-[1432px] px-5 pb-6 md:px-14">
          <header className="flex h-[68px] items-center gap-x-7 text-[1.0625rem] font-medium">
            <a
              href="/"
              className="loud mr-auto flex items-center gap-3 whitespace-nowrap text-[1.375rem]"
            >
              <Mark className="h-7" />
              No Hands Pilot
            </a>
            <nav aria-label="Site" className="hidden items-center gap-x-7 lg:flex">
              {LINKS.map(([text, href]) => (
                <a key={href} href={href} className="underline-offset-[6px] hover:underline">
                  {text}
                </a>
              ))}
            </nav>
            <ThemeSwitch />
            <a
              href="#get"
              className="loud tongue-button hidden bg-throat px-5 pb-3 pt-2 text-[1.0625rem] text-enamel hover:bg-throat-2 sm:block"
            >
              Get it for Mac
            </a>
          </header>
          <div className="mb-4 grid items-center gap-x-14 gap-y-3 lg:grid-cols-[auto_minmax(0,1fr)] lg:mb-5">
            <h1 className="loud text-[clamp(1.75rem,1.2rem+1.2vw,2.25rem)] leading-[1.06] tracking-[-0.016em] text-balance">
              Use your Mac without touching it.
            </h1>
            <p className="max-w-[64ch] text-[clamp(1.0625rem,1rem+0.35vw,1.25rem)] leading-snug">
              Say it to Wispr Flow, the dictation app, and Pilot does it. I built it after a scooter
              crash left me unable to type. It won the Builders Track of Wispr’s own challenge.
            </p>
          </div>
          <div ref={talk}>
            <Talk
              mac={mac}
              lead="Pilot,"
              roomy
              tight
              empty={
                <p className="loud text-[clamp(1.875rem,min(5.2cqw,8.4dvh),5rem)] leading-[1.16] tracking-[-0.028em]">
                  Your turn. Say something.
                </p>
              }
            />
          </div>
        </div>
      </div>
      <div className="mx-auto max-w-[1432px] px-3 pb-20 pt-6 md:px-14 md:pb-28">
        <div className="overflow-hidden rounded-[26px] border-[3px] border-ink">
          <div className="relative flex h-10 items-center gap-5 border-b-[2.5px] border-ink bg-paper px-5 text-[15px]">
            <b>{front === 'NoHandsPilot' ? 'Pilot' : front}</b>
            <span aria-hidden className="hidden gap-5 md:flex">
              {['File', 'Edit', 'View', 'Window'].map((m) => (
                <span key={m}>{m}</span>
              ))}
            </span>
            {/* the notch, with Pilot's tongue out while it's hearing you */}
            <span
              aria-hidden
              className="absolute left-1/2 top-0 h-[26px] w-[150px] -translate-x-1/2 rounded-b-[12px] bg-ink"
            />
            <a
              href="/try"
              className="ml-auto whitespace-nowrap font-semibold underline-offset-4 hover:underline"
            >
              Open it full size
            </a>
          </div>
          <Stage mac={mac} className="@container-[size] h-[clamp(420px,62dvh,580px)]" />
        </div>
      </div>
    </>
  );
}
