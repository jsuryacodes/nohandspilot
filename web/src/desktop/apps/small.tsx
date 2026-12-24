// The small ones: Terminal, Music, System Settings
import { Art, Glyph, Icon } from '../draw';
import { PANES, STATIONS } from '../sim';
import { Caret, chosen, Hit, row, StandIn, type Ctx } from './kit';

export function TerminalBody({ d }: Ctx) {
  return (
    <div className="h-full overflow-auto bg-ink p-4 font-code text-[13px] leading-[20px] text-paper [&_span]:bg-paper">
      {d.terminal.lines.map((l, i) => (
        <p key={i}>~ % {l}</p>
      ))}
      <p>
        ~ % {d.terminal.draft}
        <Caret />
      </p>
    </div>
  );
}

const seed = (station: string) => STATIONS.indexOf(station) * 7 + 3;

export function MusicBody({ d, press }: Ctx) {
  const m = d.music;
  return (
    <div className="flex h-full flex-col">
      {m.station && (
        <div className="flex h-16 shrink-0 items-center gap-3 border-b-2 border-ink px-4">
          <span className="overflow-hidden rounded-[7px] border-2 border-ink">
            <Art seed={seed(m.station)} className="size-10" />
          </span>
          <div className="min-w-0 flex-1">
            <p className="font-bold">{m.station}</p>
            <p className="text-text-2">{m.playing ? 'Playing' : 'Paused'}</p>
          </div>
          <Hit
            w="Music"
            k="player"
            press={press}
            label={m.playing ? 'Pause' : 'Play'}
            className="tongue-badge grid size-10 place-items-center bg-ink text-paper"
          >
            <Icon
              d={m.playing ? Glyph.pause : Glyph.play}
              className={`size-5 ${m.playing ? '' : 'fill-current'}`}
            />
          </Hit>
        </div>
      )}
      <div className="min-h-0 flex-1 overflow-auto p-5">
        {m.search && (
          <div className="mb-5">
            <StandIn>Searched for “{m.search}”. On your Mac, Music shows the real results.</StandIn>
          </div>
        )}
        <div className="grid grid-cols-[repeat(auto-fill,minmax(120px,1fr))] gap-4">
          {STATIONS.map((s) => (
            <Hit key={s} w="Music" k={`station:${s}`} press={press} className="group">
              <span className="block overflow-hidden rounded-field border-2 border-ink">
                <Art seed={seed(s)} className="aspect-square w-full" />
              </span>
              <span
                className={`mt-1.5 block font-bold group-hover:underline ${s === m.station ? 'underline' : ''}`}
              >
                {s}
              </span>
            </Hit>
          ))}
        </div>
      </div>
    </div>
  );
}

export function SettingsBody({ d, press }: Ctx) {
  const pane = d.settings.pane;
  return (
    <div className="flex h-full">
      <nav
        aria-label="Settings"
        className="w-[140px] shrink-0 space-y-0.5 overflow-auto border-r-2 border-ink p-2 @md:w-[200px]"
      >
        {Object.values(PANES).map((p) => (
          <Hit
            key={p}
            w="System Settings"
            k={p}
            press={press}
            className={`block w-full truncate px-2 py-1.5 font-semibold ${p === pane ? chosen : row}`}
          >
            {p}
          </Hit>
        ))}
      </nav>
      <div className="flex-1 p-5">
        <p className="loud text-[28px] leading-none">{pane}</p>
        <div className="mt-4">
          <StandIn>
            On your Mac, this is the real {pane} pane, opened straight from its settings link.
          </StandIn>
        </div>
      </div>
    </div>
  );
}
