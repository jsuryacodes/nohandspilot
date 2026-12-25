// The landing page only shows commands Pilot really runs, and the one it says Pilot doesn't know really is unknown.
import { describe, expect, test } from 'vitest';
import { brain, makeBrain } from '../brain/site';
import { align, lineFor } from '../voice/line';
import { activate, initial, runStep } from '../desktop/sim';
import { pattern } from './match';
import { phrases } from './phrases';
import { JOURNEYS, SHOW, TAUGHT, TEACH, UNKNOWN } from './said';

const plan = (text: string) => brain.plan(text, 'Google Chrome', { requireTrigger: false });

describe('every command on the landing page', () => {
  test.each([...SHOW, ...JOURNEYS])('"%s" runs, and has a voice line for every word', (text) => {
    const p = plan(text);
    expect(p.kind).toBe('run');
    const line = lineFor(text);
    expect(line).toBeDefined();
    const spans = align(line!, brain.readback(text, p)).flat();
    for (const s of spans) expect(s.to).toBeGreaterThan(s.from);
    // in order, and the last word reaches the end of the recording
    expect(spans.map((s) => s.from)).toEqual(spans.map((s) => s.from).sort((a, b) => a - b));
    expect(line!.seconds - spans[spans.length - 1].to).toBeLessThan(0.1);
  });
  test('the unknown one misses exactly one part', () => {
    const p = plan(UNKNOWN);
    expect(p.kind).toBe('unmatched');
    expect(brain.readback(UNKNOWN, p).map((x) => x.missed)).toEqual([false, true, false]);
  });
  test('teaching parses as teaching, and the taught phrase then runs', () => {
    expect(brain.plan(`Pilot, ${TEACH}`)).toEqual({
      kind: 'teach',
      phrase: TAUGHT,
      commands: ['open Notion', 'mute'],
    });
    const taught = makeBrain({ [TAUGHT]: ['open notion', 'mute'] });
    expect(taught.plan(`Pilot, ${TAUGHT}`).kind).toBe('run');
  });
});

describe('the phrase a part matched, blanks filled in', () => {
  const shown = (text: string) => {
    const p = plan(text);
    if (p.kind !== 'run') throw new Error(p.kind);
    return brain.readback(text, p).map((part) =>
      pattern(p.steps.slice(...part.steps), part.words.map((w) => w.text).join(' '))
        .map((x) => (x.slot ? `[${x.text}]` : x.text))
        .join(''),
    );
  };
  test.each([
    [JOURNEYS[0], ['open [Google Chrome]', 'new tab', 'search for [Docker networking]']],
    [JOURNEYS[1], ['open terminal']],
    [JOURNEYS[2], ['open chrome, new tab, open claude, new chat']],
    [JOURNEYS[3], ['click on [send button]']],
  ])('%s', (text, expected) => expect(shown(text)).toEqual(expected));
});

describe('every phrase in the phrasebook can be pressed', () => {
  const apps = [
    undefined,
    ...new Set(brain.config.commands.flatMap((c) => (c.app ? [c.app] : []))),
  ];
  test.each(apps.flatMap((a) => phrases(a)).map((p) => [p.say]))('%s', (say) => {
    let desk = activate(initial, 'Finder');
    const p = brain.plan(say, desk.front, { requireTrigger: false });
    if (p.kind !== 'run') throw new Error(`${p.kind}: ${JSON.stringify(p)}`);
    for (const step of p.steps) {
      const r = runStep(desk, step);
      expect(r.kind, r.line).not.toBe('error');
      desk = r.desk;
    }
  });
});
