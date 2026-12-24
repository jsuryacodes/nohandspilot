// Everything on the drawn Mac is one ink: outlines, hatching and solid shapes in currentColor. No real app's icon or logo.
import { useId, type ReactNode } from 'react';
import type { App } from '../brain/site';

const line = {
  fill: 'none',
  stroke: 'currentColor',
  strokeLinecap: 'round',
  strokeLinejoin: 'round',
} as const;

/** Pilot's mark: a screen with its tongue out. */
export const Mark = ({ className = 'h-6' }: { className?: string }) => (
  <svg viewBox="0 0 36 30" aria-hidden className={className}>
    <rect x="1.75" y="1.75" width="32.5" height="26.5" rx="7" {...line} strokeWidth="3.5" />
    <path d="M10.5 2h15v9.5a7.5 7.5 0 0 1-15 0Z" fill="currentColor" />
  </svg>
);

const APP: Record<Exclude<App, 'NoHandsPilot'>, ReactNode> = {
  Finder: <path d="M8 13h8l3 3.5h13v14a2 2 0 0 1-2 2H10a2 2 0 0 1-2-2Z" fill="currentColor" />,
  'Google Chrome': (
    <g {...line} strokeWidth="2.6">
      <circle cx="20" cy="20" r="11" />
      <path d="M9 20h22M20 9c-5 4-5 18 0 22M20 9c5 4 5 18 0 22" />
    </g>
  ),
  'Visual Studio Code': <path d="m14 12-8 8 8 8M26 12l8 8-8 8" {...line} strokeWidth="3.2" />,
  Claude: (
    <path
      d="M9 12a3 3 0 0 1 3-3h16a3 3 0 0 1 3 3v11a3 3 0 0 1-3 3H19l-7 6v-6a3 3 0 0 1-3-3Z"
      fill="currentColor"
    />
  ),
  Terminal: <path d="m10 13 7 7-7 7M20 28h11" {...line} strokeWidth="3.2" />,
  Music: (
    <path
      d="M16 11.5 30 8v17.5a4 4 0 1 1-2.6-3.7V14l-8.8 2.2v12.9a4 4 0 1 1-2.6-3.7Z"
      fill="currentColor"
    />
  ),
  'System Settings': (
    <g {...line} strokeWidth="2.8">
      <path d="M8 13h13M29 13h3M8 20h4M20 20h12M8 27h13M29 27h3" />
      <circle cx="25" cy="13" r="3.2" />
      <circle cx="16" cy="20" r="3.2" />
      <circle cx="25" cy="27" r="3.2" />
    </g>
  ),
};

/** An app's glyph, for the Dock and Finder. */
export const AppGlyph = ({ app, className = 'size-10' }: { app: App; className?: string }) =>
  app === 'NoHandsPilot' ? (
    <span className={`grid place-items-center ${className}`}>
      <Mark className="w-[62%]" />
    </span>
  ) : (
    <svg viewBox="0 0 40 40" aria-hidden className={className}>
      {APP[app]}
    </svg>
  );

export const Glyph = {
  back: 'M10 3 5 8l5 5',
  forward: 'm6 3 5 5-5 5',
  reload: 'M13 8a5 5 0 1 1-1.5-3.6M13 2.5v3h-3',
  plus: 'M8 3v10M3 8h10',
  close: 'm4.5 4.5 7 7m0-7-7 7',
  search: 'M7 12A5 5 0 1 0 7 2a5 5 0 0 0 0 10ZM10.6 10.6 14 14',
  play: 'M5 3.2v9.6L13 8Z',
  pause: 'M5.5 3v10M10.5 3v10',
  folder: 'M2 4.5h4l1.5 1.5H14V12a1 1 0 0 1-1 1H3a1 1 0 0 1-1-1Z',
  file: 'M4 1.5h5.5L12.5 4.5V14a.5.5 0 0 1-.5.5H4a.5.5 0 0 1-.5-.5V2a.5.5 0 0 1 .5-.5ZM9.5 1.5v3h3',
  files: 'M3 2h6l3 3v9H3ZM9 2v3h3',
  send: 'M8 13V3M3.5 7.5 8 3l4.5 4.5',
  mic: 'M8 1.75a2.5 2.5 0 0 1 2.5 2.5v3.5a2.5 2.5 0 0 1-5 0v-3.5A2.5 2.5 0 0 1 8 1.75ZM3 7.5a5 5 0 0 0 10 0M8 12.5v2',
};
export const Icon = ({ d, className = 'size-4' }: { d: string; className?: string }) => (
  <svg
    viewBox="0 0 16 16"
    aria-hidden
    className={`shrink-0 ${className}`}
    {...line}
    strokeWidth="1.8"
  >
    <path d={d} />
  </svg>
);

/** A picture for a video or a station, printed in one ink: a solid shape over hatching. `seed` picks which. */
export function Art({ seed, className = '' }: { seed: number; className?: string }) {
  const id = useId();
  const angle = (seed * 37) % 180;
  const gap = 5 + (seed % 4);
  const x = 44 + ((seed * 13) % 72);
  const shape = [
    <circle key="a" cx={x} cy="46" r="26" fill="currentColor" />,
    <path key="b" d="M0 66c26-22 46 10 80-8s54-20 80-2v34H0Z" fill="currentColor" />,
    <g key="c" {...line} strokeWidth="7">
      <path d="M44 96a36 36 0 0 1 72 0M60 96a20 20 0 0 1 40 0M28 96a52 52 0 0 1 104 0" />
    </g>,
    <path key="d" d={`M${x - 26} 78 ${x} 18l26 60Z`} fill="currentColor" />,
  ][seed % 4];
  return (
    <svg
      viewBox="0 0 160 90"
      preserveAspectRatio="xMidYMid slice"
      aria-hidden
      className={`block bg-paper text-ink ${className}`}
    >
      <defs>
        <pattern
          id={id}
          width={gap}
          height={gap}
          patternUnits="userSpaceOnUse"
          patternTransform={`rotate(${angle})`}
        >
          <path d={`M0 0V${gap}`} stroke="currentColor" strokeWidth="2.2" />
        </pattern>
      </defs>
      <rect width="160" height="90" fill={`url(#${id})`} />
      {shape}
    </svg>
  );
}
