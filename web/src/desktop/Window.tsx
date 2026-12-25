import { useEffect, useRef, useState, type PointerEvent, type ReactNode } from 'react';
import { useReducedMotion } from '../hooks';

export interface Rect {
  x: number;
  y: number;
  w: number;
  h: number;
}
interface Props {
  label: string;
  title: ReactNode;
  plain: boolean; // a plain title gets the active window's stripes behind it; tabs don't
  active: boolean;
  z: number;
  rect: Rect;
  full?: Rect; // set while full screen
  minimised: boolean;
  hidden: boolean;
  bounds: { width: number; height: number };
  onFocus: () => void;
  onClose: () => void;
  onMinimise: () => void;
  onFull: () => void;
  children: ReactNode;
}

/** A Mac window in one ink. Dragged by its title bar, brought forward by a click; the front one has the striped bar. */
export function Window(p: Props) {
  const [moved, setMoved] = useState({ x: 0, y: 0 });
  const grab = useRef<{ x: number; y: number }>(undefined);
  const [dragging, setDragging] = useState(false);
  const r = p.full ?? p.rect;
  const at = p.full ? { x: 0, y: 0 } : moved;
  const away = p.minimised || p.hidden;

  const onPointerMove = (e: PointerEvent) => {
    if (!grab.current) return;
    const clamp = (v: number, from: number, to: number) => Math.min(to, Math.max(from, v));
    setMoved({
      x: clamp(e.clientX - grab.current.x, 80 - r.w - r.x, p.bounds.width - 80 - r.x),
      y: clamp(e.clientY - grab.current.y, 34 - r.y, p.bounds.height - 40 - r.y),
    });
  };
  const drop = () => {
    grab.current = undefined;
    setDragging(false);
  };
  return (
    <section
      aria-label={`${p.label} window`}
      inert={away}
      data-dragging={dragging || undefined}
      className={`win absolute flex flex-col overflow-hidden border-[2.5px] border-ink bg-paper ${p.full ? '' : 'rounded-window'}`}
      style={{
        left: r.x + at.x,
        top: r.y + at.y,
        width: r.w,
        height: r.h,
        zIndex: p.z,
        opacity: away ? 0 : undefined,
        visibility: away ? 'hidden' : undefined,
        transform: p.minimised ? 'translate(-40%, 30%) scale(0.08)' : undefined,
      }}
      onPointerDownCapture={p.onFocus}
    >
      <header
        onPointerDown={(e) => {
          if (p.full || (e.target as HTMLElement).closest('button')) return;
          grab.current = { x: e.clientX - moved.x, y: e.clientY - moved.y };
          setDragging(true);
          e.currentTarget.setPointerCapture(e.pointerId);
        }}
        onPointerMove={onPointerMove}
        onPointerUp={drop}
        onPointerCancel={drop}
        className="relative flex h-10 shrink-0 cursor-default touch-none items-center border-b-2 border-ink"
      >
        {p.active && p.plain && (
          <span
            aria-hidden
            className="absolute inset-x-3 inset-y-[9px] bg-[repeating-linear-gradient(var(--color-ink)_0_2px,transparent_2px_5px)]"
          />
        )}
        <Lights {...p} />
        <div className="flex min-w-0 flex-1 self-stretch">{p.title}</div>
      </header>
      <div className="@container relative min-h-0 flex-1">{p.children}</div>
    </section>
  );
}

/** Close, minimise and full screen: three rings (the marks show on hover and focus) in 24 px hit areas. */
function Lights({ label, onClose, onMinimise, onFull }: Props) {
  const lights = [
    { name: `Close ${label}`, on: onClose, d: 'M4 4l4 4m0-4-4 4' },
    { name: `Minimise ${label}`, on: onMinimise, d: 'M3.5 6h5' },
    { name: `Full screen ${label}`, on: onFull, d: 'M4 3.5h4.5V8M8 8.5H3.5V4' },
  ];
  return (
    <div className="group/lights relative ml-1.5 flex shrink-0 items-center bg-paper px-1">
      {lights.map((l) => (
        <button
          key={l.name}
          type="button"
          aria-label={l.name}
          onClick={l.on}
          className="grid size-6 place-items-center rounded-full"
        >
          <svg
            viewBox="0 0 12 12"
            aria-hidden
            className="size-3.5 stroke-ink"
            strokeWidth="1.7"
            strokeLinecap="round"
            fill="none"
          >
            <circle cx="6" cy="6" r="5.1" />
            <path
              d={l.d}
              className="opacity-0 group-focus-within/lights:opacity-100 group-hover/lights:opacity-100"
            />
          </svg>
        </button>
      ))}
    </div>
  );
}

/** Keeps a scroll area where the simulation says it is (in screens), smoothly unless motion is reduced. */
export function useScrollTo(screens: number) {
  const ref = useRef<HTMLDivElement>(null);
  const still = useReducedMotion();
  useEffect(() => {
    const el = ref.current;
    if (el) el.scrollTo({ top: screens * el.clientHeight, behavior: still ? 'auto' : 'smooth' });
  }, [screens, still]);
  return ref;
}
