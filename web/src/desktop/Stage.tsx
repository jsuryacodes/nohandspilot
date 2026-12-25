// The Mac, drawn in one ink: a stage for whatever you say. Everything on it is real size, on every screen; on a phone
// each window simply takes the whole width.
import { useEffect, useState, type ReactNode } from 'react';
import { APPS, type App } from '../brain/site';
import { useReducedMotion, useSize } from '../hooks';
import { ChromeBody, ChromeTabs } from './apps/Chrome';
import { ClaudeBody } from './apps/Claude';
import { CodeBody, CodeTitle } from './apps/Code';
import { FinderBody, FinderTitle } from './apps/Finder';
import { Title, type Ctx } from './apps/kit';
import { HelpBody, PilotBody } from './apps/Pilot';
import { MusicBody, SettingsBody, TerminalBody } from './apps/small';
import { AppGlyph } from './draw';
import {
  activate,
  appOf,
  badged,
  closeWindow,
  focusWindow,
  frontWindow,
  isShown,
  minimise,
  toggleFull,
  type Win,
} from './sim';
import type { Mac } from './useMac';
import { Window, type Rect } from './Window';

const BODY: Record<Win, (c: Ctx) => ReactNode> = {
  'Google Chrome': (c) => <ChromeBody {...c} />,
  Finder: (c) => <FinderBody {...c} />,
  'Visual Studio Code': (c) => <CodeBody {...c} />,
  Claude: (c) => <ClaudeBody {...c} />,
  Terminal: (c) => <TerminalBody {...c} />,
  Music: (c) => <MusicBody {...c} />,
  'System Settings': (c) => <SettingsBody {...c} />,
  NoHandsPilot: (c) => <PilotBody {...c} />,
  Help: (c) => <HelpBody {...c} />,
};
const TITLE: Partial<Record<Win, (c: Ctx) => ReactNode>> = {
  'Google Chrome': (c) => <ChromeTabs {...c} />,
  Finder: (c) => <FinderTitle {...c} />,
  'Visual Studio Code': (c) => <CodeTitle {...c} />,
};
const NAME: Partial<Record<Win, string>> = {
  NoHandsPilot: 'No Hands Pilot',
  Help: 'What can I say?',
};

// Where each window opens on a wide stage, as fractions of the room beside the Dock: x, y, width, height
const SPOTS: Record<Win, [number, number, number, number]> = {
  'Google Chrome': [0.02, 0, 0.66, 0.97],
  'Visual Studio Code': [0.18, 0.04, 0.62, 0.94],
  Claude: [0.4, 0.02, 0.56, 0.96],
  Terminal: [0.06, 0.4, 0.46, 0.58],
  Finder: [0.12, 0.08, 0.54, 0.82],
  Music: [0.42, 0.05, 0.5, 0.92],
  'System Settings': [0.26, 0.05, 0.5, 0.9],
  NoHandsPilot: [0.24, 0, 0.5, 1],
  Help: [0.52, 0, 0.47, 1],
};
const WIDE = 720;
const DOCK = 72;

function rectFor(w: Win, W: number, H: number): Rect {
  if (W < WIDE) return { x: 8, y: 10, w: W - 16, h: Math.max(200, H - DOCK - 20) };
  const room = { x: DOCK + 12, y: 14, w: W - DOCK - 26, h: H - 28 };
  const [fx, fy, fw, fh] = SPOTS[w];
  const width = Math.min(room.w, Math.max(480, fw * room.w));
  const height = Math.min(room.h, Math.max(300, fh * room.h));
  return {
    x: room.x + Math.min(fx * room.w, room.w - width),
    y: room.y + Math.min(fy * room.h, room.h - height),
    w: width,
    h: height,
  };
}

export function Stage({ mac, className = '' }: { mac: Mac; className?: string }) {
  const { desk, act, press, run } = mac;
  const [box, { width: W, height: H }] = useSize<HTMLDivElement>();
  const ctx: Ctx = { d: desk, press, act, run };
  const front = frontWindow(desk);
  const full = desk.full && isShown(desk, desk.full) ? desk.full : undefined;
  return (
    <div
      ref={box}
      role="region"
      aria-label="A Mac, drawn"
      className={`relative select-none overflow-hidden text-[14px] leading-[1.4] ${className}`}
      onPointerDownCapture={mac.takeOver}
    >
      <div
        className="absolute inset-0"
        onPointerDown={() =>
          act((d) => ({ ...d, front: 'Finder', focus: undefined, numbers: false }))
        }
      />
      {W > 0 &&
        desk.windows.map((w, z) => (
          <Window
            key={w}
            label={NAME[w] ?? w}
            title={TITLE[w]?.(ctx) ?? <Title>{NAME[w] ?? w}</Title>}
            plain={w !== 'Google Chrome'}
            active={w === front}
            z={10 + z}
            rect={rectFor(w, W, H)}
            full={full === w ? { x: 0, y: 0, w: W, h: H } : undefined}
            minimised={desk.minimised.includes(w)}
            hidden={!isShown(desk, w) && !desk.minimised.includes(w)}
            bounds={{ width: W, height: H }}
            onFocus={() => w !== front && act((d) => focusWindow(d, w))}
            onClose={() => act((d) => closeWindow(d, w))}
            onMinimise={() => act((d) => minimise(d, w))}
            onFull={() => act((d) => toggleFull(d, w))}
          >
            {BODY[w](ctx)}
          </Window>
        ))}
      <Marks mac={mac} box={box} front={front} width={W} />
      {!(full && full === front) && (
        <Dock
          wide={W >= WIDE}
          running={desk.running}
          front={desk.front}
          onOpen={(app) =>
            act((d) => (appOf(app) === d.front && frontWindow(d) ? d : activate(d, app)))
          }
        />
      )}
    </div>
  );
}

/** At the side on a wide stage, so windows keep their height; along the bottom on a phone. */
function Dock({
  wide,
  running,
  front: active,
  onOpen,
}: {
  wide: boolean;
  running: App[];
  front: App;
  onOpen: (app: App) => void;
}) {
  return (
    <nav
      aria-label="Dock"
      className={
        wide
          ? 'absolute inset-y-0 left-2.5 z-[900] flex items-center'
          : 'absolute inset-x-0 bottom-2 z-[900] flex justify-center'
      }
    >
      <ul
        className={`flex rounded-[18px] border-[2.5px] border-ink bg-paper p-1 ${wide ? 'flex-col' : ''}`}
      >
        {APPS.map((app) => (
          <li key={app} className="group relative">
            <button
              type="button"
              aria-label={running.includes(app) ? `${app}, open` : app}
              onClick={() => onOpen(app)}
              className={`relative grid size-[clamp(38px,5.6cqh,46px)] place-items-center rounded-[12px] ${app === active && running.includes(app) ? 'bg-ink text-paper' : 'text-ink hover:bg-hush'}`}
            >
              <AppGlyph app={app} className="size-[84%]" />
              {running.includes(app) && app !== active && (
                <span
                  aria-hidden
                  className={`absolute rounded-full bg-ink ${wide ? '-left-1 h-4 w-[3px]' : '-bottom-1 h-[3px] w-4'}`}
                />
              )}
            </button>
            <span
              aria-hidden
              className={`pointer-events-none absolute whitespace-nowrap rounded-[7px] bg-ink px-2 py-1 font-semibold text-paper opacity-0 transition group-hover:opacity-100 ${wide ? 'left-[calc(100%+12px)] top-1/2 -translate-y-1/2' : 'bottom-[calc(100%+12px)] left-1/2 -translate-x-1/2'}`}
            >
              {app}
            </span>
          </li>
        ))}
      </ul>
    </nav>
  );
}

/** Numbers on everything clickable in the front window, and a ring around what's being clicked right now. */
function Marks({
  mac: { desk, ring, act },
  box,
  front,
  width,
}: {
  mac: Mac;
  box: React.RefObject<HTMLDivElement | null>;
  front?: Win;
  width: number;
}) {
  const still = useReducedMotion();
  const [spots, setSpots] = useState<
    { id: string; n: number; x: number; y: number; w: number; h: number }[]
  >([]);
  const { numbers } = desk;
  const active = desk.chrome.active;
  useEffect(() => {
    if (!front || (!numbers && !ring)) return;
    const measure = () => {
      const stage = box.current?.getBoundingClientRect();
      if (!stage) return;
      const ids = ring ? [ring] : badged(desk, front).map((c) => c.id);
      setSpots(
        ids.flatMap((id, i) => {
          const el = box.current?.querySelector(`[data-click="${CSS.escape(id)}"]`);
          const r = el?.getBoundingClientRect();
          // only what's on screen is marked: inside its window, not scrolled out of view
          const win = el?.closest('section')?.getBoundingClientRect();
          const seen =
            r && win && r.width && r.top >= win.top && r.top < win.bottom && r.left < win.right;
          return seen
            ? [
                {
                  id,
                  n: i + 1,
                  x: r.left - stage.left,
                  y: r.top - stage.top,
                  w: r.width,
                  h: Math.min(r.height, win.bottom - r.top),
                },
              ]
            : [];
        }),
      );
    };
    const t = window.setTimeout(measure, ring || still ? 0 : 320); // after the window has opened
    return () => window.clearTimeout(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps -- measured when the marks or the layout change, not on every edit
  }, [numbers, ring, front, active, width, still]);
  useEffect(() => {
    if (!numbers) return;
    const t = window.setTimeout(() => act((d) => ({ ...d, numbers: false })), 20_000); // like the real ones
    return () => window.clearTimeout(t);
  }, [numbers, act]);

  if (ring)
    return spots
      .filter((s) => s.id === ring)
      .map((s) => (
        <span
          key="ring"
          aria-hidden
          className="pointer-events-none absolute z-[960] rounded-[14px] border-[5px] border-mint outline-[2.5px] outline-throat"
          style={{ left: s.x - 7, top: s.y - 7, width: s.w + 14, height: s.h + 14 }}
        />
      ));
  if (!numbers) return null;
  return spots.map((s) => (
    <span
      key={s.id}
      aria-hidden
      className="loud tongue-badge on-state pointer-events-none absolute z-[950] border-2 border-throat bg-tongue px-1.5 pb-0.5 text-[15px] leading-[19px]"
      style={{ left: Math.max(2, s.x - 6), top: Math.max(2, s.y - 8) }}
    >
      {s.n}
    </span>
  ));
}
