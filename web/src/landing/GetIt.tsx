import { GITHUB_URL, LICENSE_URL, PROFILE_URL, RELEASES_URL } from '../config';
import { Mark } from '../desktop/draw';
import { SETUP } from '../setup';

/** Mint: done. */
export function GetIt() {
  return (
    <section
      id="get"
      aria-labelledby="get-title"
      className="on-state tongue-big relative z-10 bg-mint"
    >
      <div className="mx-auto max-w-[1432px] px-5 py-20 md:px-14 md:py-28">
        <div className="grid grid-cols-1 gap-x-16 gap-y-12 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.1fr)]">
          <div>
            <h2 id="get-title" className="loud text-loud-1 text-balance">
              <span className="quiet">Now put your</span> hands down
            </h2>
            <div className="mt-9 flex flex-wrap gap-3">
              <a
                href={RELEASES_URL}
                className="loud tongue-button bg-throat px-7 pb-4 pt-3 text-loud-3 text-mint hover:bg-throat-2"
              >
                Download for Mac
              </a>
              <a
                href="/try"
                className="loud tongue-button border-[3px] border-throat px-7 pb-4 pt-3 text-loud-3 hover:bg-hush"
              >
                Try it here first
              </a>
            </div>
            <p className="mt-7 max-w-[42ch] text-body">
              Free and open source. It needs macOS 13 or later and Wispr Flow. Or{' '}
              <a href={GITHUB_URL} className="font-semibold underline underline-offset-4">
                read the code
              </a>{' '}
              and build it yourself, which skips step&nbsp;1:
            </p>
            <pre
              tabIndex={0}
              aria-label="Commands to build it yourself"
              className="mt-4 max-w-full overflow-x-auto rounded-[14px_14px_34px_34px] bg-throat px-6 pb-6 pt-5 font-code text-[0.9375rem] leading-relaxed text-mint"
            >{`git clone ${GITHUB_URL}
cd nohandspilot
app/build.sh`}</pre>
          </div>
          <ol className="border-t-[2.5px] border-throat">
            {SETUP.map((s, i) => (
              <li
                key={s.title}
                className="grid grid-cols-[2.25rem_1fr] gap-x-3 border-b-2 border-throat/30 py-5"
              >
                <span className="loud text-loud-2 leading-none">{i + 1}</span>
                <div>
                  <h3 className="text-[1.25rem] font-bold leading-tight">{s.title}</h3>
                  <p className="mt-1.5 max-w-[56ch] text-body">{s.text}</p>
                </div>
              </li>
            ))}
          </ol>
        </div>
      </div>
    </section>
  );
}

export function Footer() {
  return (
    <footer className="on-throat -mt-[72px] bg-throat pt-[72px]">
      <div className="mx-auto flex max-w-[1432px] flex-wrap items-center justify-between gap-x-10 gap-y-5 px-5 py-12 md:px-14">
        <p className="flex max-w-[62ch] items-center gap-4 text-text">
          <Mark className="h-8 shrink-0 text-ink" />
          Built for No Hands: The Wispr Challenge by WeMakeDevs and Wispr Flow. Not affiliated with
          Wispr.
        </p>
        <nav aria-label="Footer" className="flex flex-wrap gap-x-7 gap-y-2 font-medium text-ink">
          {[
            ['GitHub', GITHUB_URL],
            ['MIT licence', LICENSE_URL],
            ['jsuryacodes', PROFILE_URL],
          ].map(([text, href]) => (
            <a key={href} href={href} className="underline-offset-4 hover:underline">
              {text}
            </a>
          ))}
        </nav>
      </div>
    </footer>
  );
}
