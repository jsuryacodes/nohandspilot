// Shared by the drawn apps. They only draw the simulation's state (sim.ts): a click calls `press` with the element's
// id, the same thing "click …" and "click 3" reach, and `act` is for plain mouse moves like picking a tab.
import type { ReactNode } from 'react';
import { cid, type Desk, type Win } from '../sim';

export interface Ctx {
  d: Desk;
  press: (id: string) => void;
  act: (change: (d: Desk) => Desk) => void;
  run: (command: string) => void;
}

/** Something "click" can reach: a real button, tagged so "show numbers" can find it for its badge. */
export function Hit({
  w,
  k,
  press,
  className = '',
  children,
  label,
}: {
  w: Win;
  k: string;
  press: Ctx['press'];
  className?: string;
  children: ReactNode;
  label?: string;
}) {
  const id = cid(w, k);
  return (
    <button
      type="button"
      data-click={id}
      aria-label={label}
      onClick={() => press(id)}
      className={`text-left ${className}`}
    >
      {children}
    </button>
  );
}

export const Caret = () => (
  <span
    aria-hidden
    className="ml-px inline-block h-[1.1em] w-0.5 translate-y-[0.18em] animate-blink bg-ink"
  />
);

/** A window's title, on a gap in the stripes. */
export const Title = ({ children }: { children: ReactNode }) => (
  <div className="pointer-events-none absolute inset-x-24 inset-y-0 grid place-items-center">
    <span className="max-w-full truncate bg-paper px-3 text-[15px] font-bold">{children}</span>
  </div>
);

/** Says plainly that a page is a stand-in. */
export const StandIn = ({ children }: { children: ReactNode }) => (
  <p className="rounded-field border-2 border-dashed border-ink/60 px-3 py-2 text-[13px] text-text-2">
    {children}
  </p>
);

export const field = 'rounded-full border-2 border-ink bg-paper';
export const row = 'rounded-[7px] hover:bg-hush';
/** The chosen row, tab or pane: the ink inverted. */
export const chosen = 'rounded-[7px] bg-ink text-paper';
