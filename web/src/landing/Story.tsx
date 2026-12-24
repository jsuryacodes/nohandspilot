import { useState } from 'react';
import { V1_URL, WALKTHROUGH_URL, WINNING_VIDEO } from '../config';
import { Glyph, Icon } from '../desktop/draw';

/** Why it exists, set the way I'd say it, and the video that won. */
export function Story() {
  return (
    <section
      aria-labelledby="story-title"
      className="on-throat -mt-[72px] bg-throat pt-[72px] text-text"
    >
      <div className="mx-auto max-w-[1432px] px-5 py-20 md:px-14 md:py-28">
        <h2 id="story-title" className="sr-only">
          Why I built it
        </h2>
        <p className="text-[clamp(2.25rem,1.1rem+4.6vw,5.25rem)] leading-none tracking-[-0.026em] text-balance text-ink">
          <span className="quiet">On 17 October</span>{' '}
          <span className="loud">I skidded off my scooter.</span>
        </p>
        <div className="mt-8 grid gap-x-14 gap-y-5 text-lead md:grid-cols-2">
          <p className="max-w-[46ch]">
            After that I couldn’t type and could barely use the trackpad. Wispr Flow let me write by
            voice, but I still couldn’t open apps, switch tabs or click anything. So I built No
            Hands Pilot.
          </p>
          <p className="max-w-[46ch]">
            It’s for anyone who uses Wispr Flow and wants to go fully hands-free, especially people
            who can’t comfortably use a keyboard or trackpad.
          </p>
        </div>
        <div className="mt-16 grid items-end gap-x-14 gap-y-8 lg:mt-24 lg:grid-cols-[minmax(0,1.9fr)_minmax(0,1fr)]">
          <Video />
          <div>
            <h3 className="loud text-loud-2 text-ink">It won the Builders Track</h3>
            <p className="mt-3 text-lead">of No Hands: The Wispr Challenge, October 2026.</p>
            <p className="mt-6 text-lead">
              <a
                href={V1_URL}
                className="font-semibold text-ink underline decoration-2 underline-offset-[6px] hover:decoration-4"
              >
                This is the version that won the Wispr challenge. I’ve redesigned the UI since.
              </a>
            </p>
            <p className="mt-6">
              <a href={WALKTHROUGH_URL} className="underline underline-offset-4 hover:decoration-2">
                Watch the full walkthrough, 11 minutes
              </a>
            </p>
          </div>
        </div>
      </div>
    </section>
  );
}

/** The poster is a frame of the video, served from here: YouTube only loads once you press play. */
function Video() {
  const [playing, setPlaying] = useState(false);
  return (
    <div className="relative aspect-video overflow-hidden rounded-[14px_14px_44px_44px] border-[3px] border-ink">
      {playing ? (
        <iframe
          src={`https://www.youtube-nocookie.com/embed/${WINNING_VIDEO}?autoplay=1&rel=0`}
          title="The two-minute demo that won"
          allow="autoplay; encrypted-media; picture-in-picture; fullscreen"
          className="absolute inset-0 size-full"
        />
      ) : (
        <button
          type="button"
          onClick={() => setPlaying(true)}
          className="group absolute inset-0 size-full"
        >
          <img
            src="/winning-video.webp"
            alt="Me, submitting this project to the challenge by voice"
            width={1072}
            height={603}
            loading="lazy"
            className="size-full object-cover"
          />
          <span className="loud tongue-button absolute bottom-5 left-5 flex items-center gap-3 bg-tongue px-6 pb-4 pt-3 text-loud-3 text-throat group-hover:bg-tongue-light md:bottom-8 md:left-8">
            <Icon d={Glyph.play} className="size-6 fill-current" />
            Play the 2-minute demo
          </span>
        </button>
      )}
    </div>
  );
}
