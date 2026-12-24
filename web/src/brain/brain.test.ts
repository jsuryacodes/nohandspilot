// Checks the Brain on every sentence in commands/cases.json, the list the Swift Brain is checked on too
// (app/Sources/BrainCheck), with the real commands.json.
import commands from '@commands';
import { describe, expect, test } from 'vitest';
import list from '../../../commands/cases.json';
import { Brain, type Config, type Plan, type SlotValues, type Step } from './brain';
import { hands, type Hand, type Part } from './readback';

interface Case {
  text: string;
  app?: string;
  trigger?: boolean;
  wake?: boolean;
  typos?: boolean;
  taught?: Record<string, string[]>;
  why?: string;
  // what to expect: at least one of these
  actions?: object[] | null;
  plan?: object;
  readback?: string;
  suggestion?: boolean;
}
const KEYS = 'text app trigger wake typos taught why actions plan readback suggestion'.split(' ');

const { apps, appAliases, slots, menus } = list.fixtures;
function makeBrain(taught: Record<string, string[]> = {}) {
  const config = commands as Config;
  const macros = { ...taught, ...config.macros };
  const b = new Brain({ ...config, macros }, apps, appAliases, slots as unknown as SlotValues);
  b.menuItems = (app) => (menus as Record<string, string[][]>)[app] ?? [];
  return b;
}
const brain = makeBrain();
const stepsOf = (plan: Plan): Step[] => (plan.kind === 'run' ? plan.steps : []);

/** A plan as cases.json writes it: without the steps (those are `actions`) and the suggestion. */
function outline(plan: Plan) {
  if (plan.kind === 'run') return { kind: 'run' };
  return plan.kind === 'unmatched' ? { kind: plan.kind, segment: plan.segment } : plan;
}

/** A readback on one line: used words in capitals, "> " before what the hands do, "?" before a miss. */
function shown(parts: Part[], steps: Step[]) {
  const hand = (h: Hand) => {
    if (h.kind === 'app') return h.name;
    if (h.kind === 'keys') return h.keys.join('') + (h.times > 1 ? `x${h.times}` : '');
    return h.kind === 'types' ? `'${h.text}'` : h.text;
  };
  return parts
    .map((p) => {
      const words = p.words.map((w) => (w.used ? w.text.toUpperCase() : w.text.toLowerCase()));
      const does = steps.slice(...p.steps).flatMap(hands);
      return (p.missed ? '?' : '') + [words.join(' '), ...does.map(hand)].join(' > ');
    })
    .join(' | ');
}

describe.each(list.groups as { name: string; cases: Case[] }[])('$name', ({ cases }) => {
  const named = cases.map((c) => [`"${c.text}"` + (c.app ? ` in ${c.app}` : ''), c] as const);
  test.each(named)('%s', (_, c) => {
    // a misspelt key would check nothing
    expect(Object.keys(c).filter((k) => !KEYS.includes(k))).toEqual([]);
    expect.hasAssertions();
    const b = c.taught ? makeBrain(c.taught) : brain;
    const text = c.wake ? b.wakeCommand(c.text) : c.text;
    const requireTrigger = c.wake ? false : (c.trigger ?? true);
    const plan = b.plan(text, c.app, { requireTrigger, typos: c.typos ?? true });
    const steps = stepsOf(plan);
    const { actions, readback, suggestion } = c;
    expect([actions, c.plan, readback, suggestion].some((x) => x !== undefined)).toBe(true);
    if (actions !== undefined)
      expect(steps.length ? steps.flatMap((s) => s.actions) : null).toEqual(actions);
    if (c.plan) expect(outline(plan)).toEqual(c.plan);
    if (readback !== undefined) expect(shown(b.readback(text, plan), steps)).toBe(readback);
    if (suggestion)
      expect(plan.kind === 'unmatched' ? plan.suggestion : undefined).toEqual(expect.any(String));
  });
});

describe('training sentences for the speech recognizer', () => {
  const training = brain.trainingPhrases();
  test.each(list.training)('has "%s"', (t) => expect(training).toContain(t));
  test('no slot is left empty', () => expect(training.filter((t) => t.includes('{'))).toEqual([]));
});

describe('speed: far under anything you would notice, for long input too', () => {
  const time = (work: () => void) => {
    const start = performance.now();
    work();
    return performance.now() - start;
  };
  test('an everyday sentence', () => {
    const said = 'Pilot, can you open a new Chrome tab, search for Docker networking.';
    const ms = time(() => {
      for (let i = 0; i < 100; i++) brain.plan(said, 'Finder');
    });
    expect(ms / 100).toBeLessThan(5);
  });
  test('200 commands, and 1,000 dictated words', () => {
    const words = Array(1000).fill('la').join(' ');
    const ms = time(() => {
      const chain = brain.plan(`Pilot, ${Array(200).fill('new tab').join(', ')}`);
      expect(stepsOf(chain)).toHaveLength(200);
      const typed = stepsOf(brain.plan(`Pilot, type ${words}`)).flatMap((s) => s.actions);
      expect(typed).toEqual([{ kind: 'type', text: words }]);
    });
    expect(ms).toBeLessThan(500);
  });
});
