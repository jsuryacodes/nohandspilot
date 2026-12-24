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
  return (
    <>
      <main>
        <Hero />
        <Journey runMs={stats?.totalMs.median} />
        <Safety />
        <Story />
        <Phrasebook />
        <Numbers stats={stats} />
        <GetIt />
      </main>
      <Footer />
    </>
  );
}
