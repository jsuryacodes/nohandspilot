import { useEffect } from 'react';
import { useStats } from '../stats';
import { Footer, GetIt } from './GetIt';
import { Hero } from './Hero';
import { Journey } from './Journey';
import { Numbers } from './Numbers';
import { Phrasebook } from './Phrasebook';
import { Safety } from './Safety';
import { Story } from './Story';

export function Landing() {
  const stats = useStats();
  const loaded = stats !== undefined;
  useEffect(() => {
    // a link to a section ("/#get") arrives before the section does, and before the numbers above it
    if (location.hash) document.getElementById(location.hash.slice(1))?.scrollIntoView();
  }, [loaded]);
  return (
    <>
      <a
        href="#how"
        className="tongue-button sr-only z-50 bg-throat px-5 py-3 font-bold text-tongue focus:not-sr-only focus:absolute focus:left-4 focus:top-4"
      >
        Skip the demo
      </a>
      <main>
        <Hero />
        <Journey runMs={stats?.totalMs.median} />
        <Safety />
        <Story />
        <Phrasebook stats={stats} />
        <Numbers stats={stats} />
        <GetIt />
      </main>
      <Footer />
    </>
  );
}
