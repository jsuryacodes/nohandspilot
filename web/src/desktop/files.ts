// Real files from this repo, shown in the drawn VS Code: the commands the site runs on, the Swift it was ported from,
// and the README. Loaded when VS Code opens them, so they cost nothing until then.
import { config } from '../brain/site';

const LOAD: Record<string, () => Promise<{ default: string }>> = {
  'commands.json': () => import('../../../commands/commands.json?raw'),
  'Brain.swift': () => import('../../../app/Sources/PilotBrain/Brain.swift?raw'),
  'README.md': () => import('../../../README.md?raw'),
};
export const FILE_NAMES = Object.keys(LOAD);
const loaded: Record<string, string> = {};

export async function loadFile(name: string): Promise<string> {
  return (loaded[name] ??= (await LOAD[name]()).default);
}
/** How long a file is, in lines. A guess until it has loaded. */
export const lineCount = (name: string) => loaded[name]?.split('\n').length ?? 240;

/** "What can I say?", built like Pilot's own window: every phrase, by app. */
export interface HelpGroup {
  title: string;
  rows: { phrases: string[]; note?: string }[];
}
const apps = [...new Set(config.commands.flatMap((c) => (c.app ? [c.app] : [])))].sort();
export const HELP: HelpGroup[] = [
  ...[undefined, ...apps].map((app) => ({
    title: app ?? 'Anywhere',
    rows: config.commands
      .filter((c) => c.app === app)
      .map((c) => ({
        phrases: c.phrases,
        note: (c.action.keys ?? '').toUpperCase().startsWith('TODO') ? 'not set up yet' : undefined,
      })),
  })),
  {
    title: 'Macros',
    rows: Object.entries(config.macros).map(([name, lines]) => ({
      phrases: [name],
      note: lines.join(', '),
    })),
  },
  {
    title: 'Websites',
    rows: [
      {
        phrases: Object.keys(config.sites ?? {}).sort(),
        note: 'open one, or search it for something',
      },
    ],
  },
];
export const HELP_ROWS = HELP.reduce((n, g) => n + g.rows.length + 1, 0);
