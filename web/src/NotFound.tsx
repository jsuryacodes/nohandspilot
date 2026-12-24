import { Mark } from './desktop/draw';

/** A page that isn't there, in the colour for "it needs you". */
export function NotFound() {
  return (
    <main className="on-state flex min-h-dvh flex-col bg-gold px-5 py-6 md:px-14">
      <a href="/" className="loud flex items-center gap-3 self-start text-[1.375rem]">
        <Mark className="h-7" />
        No Hands Pilot
      </a>
      <div className="my-auto py-16">
        <h1 className="loud text-loud-1">
          <span className="quiet">Didn’t catch</span> that page
        </h1>
        <p className="mt-6 max-w-[48ch] text-lead">
          There’s nothing at {location.pathname}. Say it again, or go somewhere that exists:
        </p>
        <p className="mt-6 flex flex-wrap gap-x-7 gap-y-3 text-lead font-bold">
          <a href="/" className="underline decoration-2 underline-offset-[6px]">
            The front page
          </a>
          <a href="/try" className="underline decoration-2 underline-offset-[6px]">
            The Mac you can talk to
          </a>
        </p>
      </div>
    </main>
  );
}
