// The phrasebook's phrases, each with an example in its blanks, and a link that can really do it on the drawn Mac.
import type { Command } from '../brain/brain';
import { config } from '../brain/site';

const BLANK: Record<string, string> = {
  app: 'Music',
  site: 'YouTube',
  url: 'docker.com',
  folder: 'Downloads',
  profile: 'Work',
  n: '1',
  query: 'lofi beats',
  text: 'hello',
  target: 'Search',
  phrase: 'hello',
};
/** What has to be on screen first. */
const FIRST: [RegExp, string][] = [
  [/^previous_app$/, 'open Music, open Chrome'],
  [
    /^(scroll|page|zoom|click|show_numbers|hide_numbers|next_tab|previous_tab|go_to_tab|close_tab|reopen_tab)/,
    'open YouTube',
  ],
  [/^copy_link$/, 'play lofi beats on YouTube'],
  [/^(quit_app|hide_app)$/, 'open Music'],
  [/^(delete|cut|copy|select)_text$/, 'open Claude, new chat, type hello there'],
];
const PROPER: [RegExp, string][] = [
  [/\bi\b/g, 'I'],
  [/\bfinder\b/g, 'Finder'],
  [/\bbluetooth\b/g, 'Bluetooth'],
  [/\bwi-fi\b/g, 'Wi-Fi'],
  [/\bclaude\b/g, 'Claude'],
  [/\bspotlight\b/g, 'Spotlight'],
];

export interface Phrase {
  id: string;
  words: { text: string; blank: boolean }[];
  say: string;
}

export function phrase(c: Command): Phrase {
  const words = c.phrases[0]
    .split(/(\{\w+\})/)
    .filter(Boolean)
    .map((s) =>
      s.startsWith('{')
        ? { text: c.id === 'copy_link' ? 'Lofi beats live' : BLANK[s.slice(1, -1)], blank: true }
        : { text: PROPER.reduce((t, [from, to]) => t.replace(from, to), s), blank: false },
    );
  const first = c.app ? `open ${c.app}` : FIRST.find(([id]) => id.test(c.id))?.[1];
  const text = words.map((w) => w.text).join('');
  return { id: c.id, words, say: first ? `${first}, ${text}` : text };
}

/** The commands for one app (or anywhere): what I said most comes first, settings panes last. */
export function phrases(app: string | undefined, top: string[] = []): Phrase[] {
  const rank = (c: Command) => {
    const i = top.indexOf(c.id);
    return i >= 0 ? i : c.id.startsWith('settings_') ? 1000 : 500;
  };
  return config.commands
    .filter((c) => c.app === app && !c.action.keys?.startsWith('TODO'))
    .sort((a, b) => rank(a) - rank(b))
    .map(phrase);
}
