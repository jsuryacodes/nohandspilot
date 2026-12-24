import type { App } from '../../brain/site';
import { AppGlyph, Glyph, Icon } from '../draw';
import { FINDER, FOLDERS, keyPress } from '../sim';
import { Caret, chosen, field, Hit, row, Title, type Ctx } from './kit';

const isFolder = (name: string) => (FOLDERS as readonly string[]).includes(name);

export const FinderTitle = ({ d }: Ctx) => <Title>{d.finder.folder}</Title>;

export function FinderBody({ d, press, act }: Ctx) {
  const f = d.finder;
  const q = f.search.toLowerCase();
  return (
    <div className="flex h-full">
      {f.sidebar && (
        <nav
          aria-label="Favourites"
          className="w-[118px] shrink-0 space-y-0.5 border-r-2 border-ink p-2 @md:w-[160px]"
        >
          {FOLDERS.map((name) => (
            <Hit
              key={name}
              w="Finder"
              k={`side:${name}`}
              press={press}
              className={`flex w-full items-center gap-2 px-2 py-1.5 font-semibold ${name === f.folder ? chosen : row}`}
            >
              <Icon d={Glyph.folder} className="hidden size-4 @md:block" />
              <span className="truncate">{name}</span>
            </Hit>
          ))}
        </nav>
      )}
      <div className="flex min-w-0 flex-1 flex-col">
        <div className="flex h-11 shrink-0 items-center gap-2 border-b-2 border-ink px-3">
          <button
            type="button"
            aria-label="Back"
            onClick={() => act((x) => keyPress(x, 'cmd+['))}
            disabled={!f.back.length}
            className="grid size-7 place-items-center rounded-full enabled:hover:bg-hush disabled:opacity-35"
          >
            <Icon d={Glyph.back} />
          </button>
          <span className="flex-1" />
          <span
            className={`flex h-[30px] w-[190px] items-center gap-2 px-3 ${field} ${d.focus === 'search' ? 'outline-2 outline-ink' : ''}`}
          >
            <Icon d={Glyph.search} className="size-3.5" />
            <span className={f.search ? '' : 'text-text-2'}>{f.search || 'Search'}</span>
            {d.focus === 'search' && <Caret />}
          </span>
        </div>
        <div className="grid flex-1 auto-rows-min grid-cols-[repeat(auto-fill,minmax(96px,1fr))] gap-2 overflow-auto p-4">
          {FINDER[f.folder]
            .filter((x) => x.name.toLowerCase().includes(q))
            .map((x) => (
              <Hit
                key={x.name}
                w="Finder"
                k={`file:${x.name}`}
                press={press}
                className="flex flex-col items-center gap-1.5 rounded-field p-2 text-center hover:bg-hush"
              >
                {x.open && !isFolder(x.open) ? (
                  <AppGlyph app={x.open as App} className="size-12" />
                ) : (
                  <Icon
                    d={x.open ? Glyph.folder : Glyph.file}
                    className={`size-12 [stroke-width:1] ${x.open ? 'fill-ink' : ''}`}
                  />
                )}
                <span className="line-clamp-2 break-words text-[13px] leading-tight">{x.name}</span>
              </Hit>
            ))}
        </div>
      </div>
    </div>
  );
}
