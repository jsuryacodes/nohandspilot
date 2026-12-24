import type { Step } from '../brain/brain';
import { brain, config } from '../brain/site';

/** The phrase in commands.json that a part of a sentence matched, with its blanks filled in. A macro is its commands. */
export function pattern(steps: Step[], said: string): { text: string; slot?: boolean }[] {
  const key = brain.normalize(said);
  const macro = Object.entries(config.macros).find(([name]) => brain.normalize(name) === key);
  if (macro) return [{ text: macro[1].join(', ') }];
  const step = steps[0];
  const words = new Set(key.split(' '));
  const literal = (phrase: string) =>
    brain
      .normalize(phrase.replace(/\{\w+\}/g, ' '))
      .split(' ')
      .filter(Boolean);
  const phrases = config.commands.find((c) => c.id === step.id)?.phrases ?? [];
  const best = phrases
    .filter((p) => literal(p).every((w) => words.has(w)))
    .sort((a, b) => literal(b).length - literal(a).length)[0];
  if (!best) return [{ text: step.say }];
  return best
    .split(/(\{\w+\})/)
    .filter(Boolean)
    .map((s) => {
      if (!s.startsWith('{')) return { text: s };
      const name = s.slice(1, -1);
      const click = step.actions.find((a) => a.kind === 'click');
      return { text: click?.target ?? step.slots[name] ?? name, slot: true };
    });
}
