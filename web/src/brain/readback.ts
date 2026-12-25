// Port of app/Sources/PilotBrain/Readback.swift: a sentence as the screen shows it. Its parts in the order you said
// them, the words Pilot used, and what its hands do for each step. Keep the two identical.
import type { Action, Step } from './brain';

export interface Word {
  text: string;
  used: boolean; // false: a word the matcher skipped ("can you", "please")
}
export interface Part {
  words: Word[];
  steps: [from: number, to: number]; // the plan's steps this part makes (to is exclusive); from === to when nothing runs
  missed: boolean; // the part Pilot didn't understand
}

/** What Pilot's hands do, in the words and keys you'd use yourself. */
export type Hand =
  | { kind: 'app'; name: string } // comes to the front
  | { kind: 'keys'; keys: string[]; times: number } // ["⌘", "T"]
  | { kind: 'types'; text: string }
  | { kind: 'does'; text: string }; // anything else, as a short phrase: "scrolls down"

const does = (text: string): Hand => ({ kind: 'does', text });

/** What a step does, in order. Waits aren't shown, and a key pressed several times is one entry. */
export function hands(step: Pick<Step, 'actions'>): Hand[] {
  const out: Hand[] = [];
  for (const a of step.actions) {
    const h = hand(a);
    const last = out[out.length - 1];
    if (h?.kind === 'keys' && last?.kind === 'keys' && last.keys.join() === h.keys.join())
      out[out.length - 1] = { ...last, times: last.times + h.times };
    else if (h) out.push(h);
  }
  return out;
}

const MEDIA: Record<string, string> = {
  play: 'plays',
  pause: 'pauses',
  playPause: 'plays or pauses',
  next: 'skips to the next track',
  previous: 'goes back a track',
  volumeUp: 'turns the volume up',
  volumeDown: 'turns the volume down',
  mute: 'mutes the sound',
};

function hand(a: Action): Hand | undefined {
  switch (a.kind) {
    case 'wait':
      return undefined;
    case 'openApp':
      return { kind: 'app', name: a.app };
    case 'keys':
      return { kind: 'keys', keys: keycaps(a.keys), times: 1 };
    case 'type':
      return a.text.includes('{selection}')
        ? does('types the selected text')
        : { kind: 'types', text: a.text };
    case 'quitApp':
      return does(`quits ${a.app}`);
    case 'hideApp':
      return does(`hides ${a.app}`);
    case 'previousApp':
      return does('goes back to the last app');
    case 'openURL': {
      if (a.url.includes('{selection}')) return does('looks up the selected text');
      if (a.url.startsWith('x-apple.systempreferences:'))
        return does('opens System Settings there');
      const host = /^[a-z]+:\/\/([^/?#]+)/i.exec(a.url)?.[1];
      return does(`opens ${host ? host.replace(/^www\./, '') : a.url}`);
    }
    case 'chromeProfile':
      return does('opens Chrome in that profile');
    case 'scroll':
      return does(`scrolls ${a.direction}`);
    case 'media':
      return does(MEDIA[a.key] ?? a.key);
    case 'help':
      return does('shows what you can say');
    case 'menu':
      return does(`picks ${a.path.join(' › ')}`);
    case 'click':
      return does(/^\d+$/.test(a.target) ? `clicks number ${a.target}` : `clicks “${a.target}”`);
    case 'numbers':
      return does(a.show ? 'numbers what you can click' : 'clears the numbers');
    case 'playMusic':
      return does(`plays “${a.query}”`);
    case 'pasteScreenshot':
      return does('pastes your latest screenshot');
    case 'uploadScreenshot':
      return does('picks your latest screenshot');
    case 'copyLink':
      return does(`copies the link “${a.target}”`);
    case 'selectText': {
      const verb = { delete: 'deletes', cut: 'cuts', copy: 'copies' }[a.op] ?? 'selects';
      return does(`${verb} “${a.phrase}”`);
    }
    case 'openFile': {
      const short = a.name.split('/').filter(Boolean).pop() ?? a.name;
      if (a.reveal) return does(`shows “${short}” in Finder`);
      return does(a.name.startsWith('/') ? `opens ${short}` : `finds and opens “${short}”`);
    }
    case 'listen':
      return does(a.on ? 'listens for “Pilot”' : 'stops listening');
    case 'dictate':
      return does('starts Wispr Flow for dictation');
    case 'notConfigured':
      return does('isn’t set up yet');
  }
}

const ORDER = ['fn', 'ctrl', 'opt', 'shift', 'cmd'];
// prettier-ignore
const GLYPHS: Record<string, string> = {
  fn: 'fn', ctrl: '⌃', opt: '⌥', shift: '⇧', cmd: '⌘', enter: '↩', esc: 'esc', tab: '⇥', space: 'space',
  delete: '⌫', up: '↑', down: '↓', left: '←', right: '→',
};
// prettier-ignore
const NAMES: Record<string, string> = {
  control: 'ctrl', option: 'opt', alt: 'opt', command: 'cmd', return: 'enter', escape: 'esc', backspace: 'delete',
};
/** "cmd+shift+t" → ["⇧", "⌘", "T"], in the order Mac menus write them. */
export function keycaps(keys: string): string[] {
  const parts = keys
    .toLowerCase()
    .split('+')
    .filter(Boolean)
    .map((k) => NAMES[k] ?? k);
  return [
    ...ORDER.filter((k) => parts.includes(k)),
    ...parts.filter((k) => !ORDER.includes(k)),
  ].map((k) => GLYPHS[k] ?? k.toUpperCase());
}
