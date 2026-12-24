import type { ReactNode } from 'react';
import { AppGlyph, Art, Glyph, Icon } from '../draw';
import { NEW_TAB, page, type Page } from '../pages';
import { closeTab, keyPress, newTab, selectTab, tabOf, urlOf, type Tab, type Win } from '../sim';
import { useScrollTo } from '../Window';
import { Caret, field, Hit, StandIn, type Ctx } from './kit';
import { Readme } from './Readme';

const W: Win = 'Google Chrome';

/** Chrome shows addresses decoded: "search?q=Docker networking", not %20. */
const decoded = (s: string) => {
  try {
    return decodeURIComponent(s);
  } catch {
    return s;
  }
};

export function ChromeTabs({ d, act }: Ctx) {
  const c = d.chrome;
  return (
    <div className="flex min-w-0 flex-1 items-end gap-1 pl-1 pr-2">
      {c.tabs.map((t, i) => {
        const p = page(urlOf(t));
        const on = i === c.active;
        return (
          <div
            key={t.id}
            className={`flex h-8 min-w-0 max-w-[230px] flex-1 items-center rounded-t-[10px] border-2 border-b-0 border-ink pl-3 pr-1 ${on ? 'bg-ink text-paper' : 'hover:bg-hush'}`}
          >
            <button
              type="button"
              aria-current={on ? 'page' : undefined}
              onClick={() => act((x) => selectTab(x, i))}
              className="flex min-w-0 flex-1 items-center gap-2 text-left"
            >
              {t.playing && <Icon d={Glyph.play} className="size-3 fill-current" />}
              <span className="truncate text-[13px] font-semibold">{p.title}</span>
            </button>
            <button
              type="button"
              aria-label={`Close ${p.title}`}
              onClick={() => act((x) => closeTab(x, i))}
              className="grid size-6 shrink-0 place-items-center rounded-full"
            >
              <Icon d={Glyph.close} className="size-3.5" />
            </button>
          </div>
        );
      })}
      <button
        type="button"
        aria-label="New tab"
        onClick={() => act((x) => newTab(x, NEW_TAB))}
        className="mb-1 grid size-6 shrink-0 place-items-center rounded-full hover:bg-hush"
      >
        <Icon d={Glyph.plus} />
      </button>
    </div>
  );
}

export function ChromeBody(ctx: Ctx) {
  const { d, act } = ctx;
  const t = tabOf(d);
  const ref = useScrollTo(t?.scroll ?? 0);
  if (!t) return null;
  const url = urlOf(t);
  const editing = d.focus === 'address';
  const typed = editing && t.draft !== undefined;
  const address = url === NEW_TAB ? '' : decoded(url.replace(/^https:\/\/(www\.)?/, ''));
  const tool = (label: string, glyph: string, keys: string, off = false) => (
    <button
      type="button"
      aria-label={label}
      disabled={off}
      onClick={() => act((x) => keyPress(x, keys))}
      className="grid size-7 place-items-center rounded-full enabled:hover:bg-hush disabled:opacity-35"
    >
      <Icon d={glyph} />
    </button>
  );
  return (
    <div className="flex h-full flex-col">
      <div className="flex h-11 shrink-0 items-center gap-0.5 border-b-2 border-ink px-2">
        {tool('Back', Glyph.back, 'cmd+[', t.at === 0)}
        {tool('Forward', Glyph.forward, 'cmd+]', t.at >= t.history.length - 1)}
        {tool('Reload', Glyph.reload, 'cmd+r')}
        <div
          className={`ml-1 flex h-[30px] min-w-0 flex-1 items-center gap-2 px-3 text-[14px] ${field} ${editing ? 'outline-2 outline-ink' : ''}`}
        >
          <span className="sr-only">Address: </span>
          <span className={`truncate ${editing && !typed && address ? 'bg-hush' : ''}`}>
            {typed
              ? t.draft
              : address || <span className="text-text-2">Search Google or type a URL</span>}
          </span>
          {typed && <Caret />}
        </div>
      </div>
      <div ref={ref} tabIndex={-1} className="min-h-0 flex-1 overflow-y-auto">
        <View p={page(url)} t={t} {...ctx} />
      </div>
    </div>
  );
}

function SiteBar({
  name,
  press,
  children,
}: {
  name: string;
  press: Ctx['press'];
  children?: ReactNode;
}) {
  return (
    <div className="sticky top-0 z-10 flex h-[54px] items-center gap-4 border-b-2 border-ink bg-paper px-4 @lg:px-5">
      <Hit w={W} k={name} press={press} className="loud text-[19px]">
        {name}
      </Hit>
      <Hit
        w={W}
        k="Search"
        press={press}
        className={`flex h-[34px] min-w-0 max-w-[420px] flex-1 items-center gap-2 px-3.5 ${field}`}
      >
        <Icon d={Glyph.search} />
        <span className="truncate">{children ?? 'Search'}</span>
      </Hit>
    </div>
  );
}

function View({ p, t, press }: Ctx & { p: Page; t: Tab }) {
  switch (p.kind) {
    case 'newtab':
      return (
        <div className="flex min-h-full flex-col items-center justify-center gap-6 p-6">
          <Hit
            w={W}
            k="Search Google or type a URL"
            press={press}
            className={`flex h-12 w-full max-w-[480px] items-center gap-3 px-5 text-[16px] ${field}`}
          >
            <Icon d={Glyph.search} />
            Search Google or type a URL
          </Hit>
          <div className="grid w-full max-w-[560px] grid-cols-[repeat(auto-fit,minmax(78px,1fr))] gap-2">
            {p.items.slice(1).map((it) => (
              <Hit
                key={it.name}
                w={W}
                k={it.name}
                press={press}
                className="flex flex-col items-center gap-2 rounded-field p-2 hover:bg-hush"
              >
                <span
                  aria-hidden
                  className="loud grid size-11 place-items-center rounded-full border-2 border-ink text-[19px]"
                >
                  {it.name.charAt(0)}
                </span>
                <span className="w-full truncate text-center text-[13px]">{it.name}</span>
              </Hit>
            ))}
          </div>
        </div>
      );
    case 'google':
      return (
        <div className="flex min-h-full flex-col items-center justify-center gap-6 p-8">
          <p className="loud text-[44px] tracking-[-0.02em]">Google</p>
          <Hit
            w={W}
            k="Search"
            press={press}
            className={`flex h-12 w-full max-w-[480px] items-center gap-3 px-5 text-[16px] ${field}`}
          >
            <Icon d={Glyph.search} />
            Search
          </Hit>
        </div>
      );
    case 'results':
      return (
        <div>
          <SiteBar name="Google" press={press}>
            {p.query}
          </SiteBar>
          <div className="max-w-[660px] space-y-5 px-5 py-5">
            <StandIn>
              Stand-in results. On your Mac, Pilot opens the real Google search in Chrome.
            </StandIn>
            {p.results.map((r) => (
              <Hit key={r.title} w={W} k={r.title} press={press} className="group block">
                <span className="block truncate text-[13px] text-text-2">
                  {decoded(r.url.replace(/^https:\/\//, ''))}
                </span>
                <span className="mt-0.5 block text-[19px] font-bold leading-snug group-hover:underline">
                  {r.title}
                </span>
                <span className="mt-0.5 block text-text-2">{r.text}</span>
              </Hit>
            ))}
          </div>
        </div>
      );
    case 'youtube':
    case 'ytresults':
      return (
        <div>
          <SiteBar name="YouTube" press={press}>
            {p.query || undefined}
          </SiteBar>
          <div className="grid grid-cols-[repeat(auto-fill,minmax(180px,1fr))] gap-x-4 gap-y-5 p-4 @lg:p-5">
            {p.videos.map((v) => (
              <Hit key={v.title} w={W} k={v.title} press={press} className="group block">
                <span className="relative block overflow-hidden rounded-field border-2 border-ink">
                  <Art seed={v.hue} className="aspect-video w-full" />
                  <span className="absolute bottom-0 right-0 rounded-tl-[8px] bg-ink px-2 py-0.5 text-[12px] font-bold text-paper">
                    {v.length}
                  </span>
                </span>
                <span className="mt-2 line-clamp-2 block font-bold leading-snug group-hover:underline">
                  {v.title}
                </span>
                <span className="mt-0.5 block text-[13px] text-text-2">{v.channel}</span>
              </Hit>
            ))}
          </div>
        </div>
      );
    case 'watch': {
      const v = p.video!;
      return (
        <div>
          <SiteBar name="YouTube" press={press} />
          <div className="grid gap-5 p-4 @2xl:grid-cols-[1fr_230px] @2xl:p-5">
            <div>
              <div className="relative overflow-hidden rounded-field border-2 border-ink">
                <Art seed={v.hue} className="aspect-video w-full" />
                <Hit
                  w={W}
                  k="player"
                  press={press}
                  label={t.playing ? 'Pause (k)' : 'Play (k)'}
                  className="absolute inset-0 grid place-items-center"
                >
                  <span className="tongue-button grid size-16 place-items-center bg-ink text-paper">
                    <Icon
                      d={t.playing ? Glyph.pause : Glyph.play}
                      className={`size-8 ${t.playing ? '' : 'fill-current'}`}
                    />
                  </span>
                </Hit>
              </div>
              <p className="mt-3 text-[19px] font-bold leading-snug">{v.title}</p>
              <p className="mt-0.5 text-text-2">
                {v.channel}. {t.playing ? 'Playing' : 'Paused'}
              </p>
            </div>
            <div className="space-y-3">
              {p.videos.map((n) => (
                <Hit
                  key={n.title}
                  w={W}
                  k={n.title}
                  press={press}
                  className="group grid w-full grid-cols-[96px_1fr] gap-2.5"
                >
                  <span className="overflow-hidden rounded-[7px] border-2 border-ink">
                    <Art seed={n.hue} className="aspect-video w-full" />
                  </span>
                  <span className="line-clamp-3 text-[13px] font-bold leading-snug group-hover:underline">
                    {n.title}
                  </span>
                </Hit>
              ))}
            </div>
          </div>
        </div>
      );
    }
    case 'github':
      return (
        <div>
          <SiteBar name="GitHub" press={press} />
          <div className="p-6">
            <p className="font-bold">Top repositories</p>
            <Hit
              w={W}
              k="jsuryacodes/nohandspilot"
              press={press}
              className="mt-3 flex w-full items-center gap-3 rounded-field border-2 border-ink px-4 py-3 hover:bg-hush"
            >
              <AppGlyph app="NoHandsPilot" className="size-8" />
              <span className="font-bold">jsuryacodes/nohandspilot</span>
            </Hit>
          </div>
        </div>
      );
    case 'repo':
      return (
        <div>
          <SiteBar name="GitHub" press={press} />
          <div className="max-w-[760px] p-5">
            <div className="flex flex-wrap items-center gap-3">
              <p className="mr-auto text-[19px]">
                jsuryacodes / <b>nohandspilot</b>
              </p>
              <Hit
                w={W}
                k="Releases"
                press={press}
                className="rounded-field border-2 border-ink px-3 py-1.5 font-semibold hover:bg-hush"
              >
                Releases
              </Hit>
              <Hit
                w={W}
                k="Open on GitHub"
                press={press}
                className="rounded-field border-2 border-ink bg-ink px-3 py-1.5 font-semibold text-paper"
              >
                Open on GitHub
              </Hit>
            </div>
            <div className="mt-5 rounded-field border-2 border-ink p-5">
              <Readme />
            </div>
          </div>
        </div>
      );
    case 'site':
      return (
        <div className="grid min-h-full place-items-center p-8 text-center">
          <div className="max-w-[380px]">
            <p className="loud text-[28px]">{p.host}</p>
            <p className="mt-2 text-text-2">A stand-in page. On your Mac, Chrome opens</p>
            <p className="mt-1 break-all font-semibold">{p.url}</p>
          </div>
        </div>
      );
  }
}
