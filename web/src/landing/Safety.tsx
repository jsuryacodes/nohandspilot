import { brain } from '../brain/site';
import { Sentence, type Said } from '../voice/Sentence';
import { UNKNOWN } from './said';

const plan = brain.plan(UNKNOWN, 'Google Chrome', { requireTrigger: false });
const missed: Said = {
  parts: brain.readback(UNKNOWN, plan),
  steps: [],
  phase: 'missed',
  results: [],
};

const RULES = [
  {
    title: 'All of it, or none of it',
    text: 'One part it doesn’t know, and no part runs. You never end up with half a chain.',
  },
  {
    title: 'Your dictation is yours',
    text: 'If a sentence doesn’t start with “Pilot”, it’s typed the way it always was.',
  },
  {
    title: 'It asks instead of guessing',
    text: 'When it finds two buttons with the same name, it numbers them and waits for you to choose.',
  },
  {
    title: 'Only an app’s name can be misheard',
    text: 'It forgives a slip in “Telegram”. Everything else has to match word for word, and quitting an app takes its exact name.',
  },
  {
    title: 'What you say stays on your Mac',
    text: 'It keeps a log of your commands there, for you. Dictation that isn’t for Pilot is never written down.',
  },
  {
    title: 'It listens for one word',
    text: 'Hands-free, your Mac listens for “Pilot” and nothing else, without the internet. Wispr Flow writes every word after that.',
  },
];

/** The ground is gold, the colour for "it needs you". */
export function Safety() {
  return (
    <section aria-labelledby="safe-title" className="on-state tongue-big relative z-10 bg-gold">
      <div className="mx-auto max-w-[1432px] px-5 py-20 md:px-14 md:py-28">
        <h2 id="safe-title" className="loud max-w-[15ch] text-loud-1 text-balance">
          When it isn’t sure, it does nothing
        </h2>
        <div className="mt-14 md:mt-20">
          <p className="mb-3 text-lead">Say this, for example:</p>
          <Sentence said={missed} />
          <p className="mt-4 text-body font-semibold">
            Chrome stays shut. It tells you which part it didn’t catch, and you can teach it there
            and then: “Pilot, teach that: scroll down”.
          </p>
        </div>
        <ul className="mt-14 grid gap-x-12 gap-y-9 sm:grid-cols-2 lg:grid-cols-3">
          {RULES.map((r) => (
            <li key={r.title} className="border-t-[2.5px] border-throat pt-4">
              <h3 className="loud text-loud-3">{r.title}</h3>
              <p className="mt-2 max-w-[40ch] text-body">{r.text}</p>
            </li>
          ))}
        </ul>
      </div>
    </section>
  );
}
