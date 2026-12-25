// Port of app/Sources/PilotBrain/Brain.swift: text in, plan out. The matching rules are documented at the top
// of that file. Keep the two identical; if they ever disagree, the Swift is right.
import type { Part, Word } from './readback';

export interface Site {
  url: string;
  search?: string;
}

export interface ActionSpec {
  type: string;
  keys?: string;
  text?: string;
  url?: string;
  key?: string;
  steps?: string[];
  direction?: string;
  amount?: number;
  note?: string;
  folder?: boolean;
  reveal?: boolean;
  repeat?: boolean; // keys: press them {n} times
  op?: string; // selectText: select, delete, cut or copy
}

export interface Command {
  id: string;
  app?: string;
  phrases: string[];
  action: ActionSpec;
  say?: string;
}

export interface Config {
  triggerWords: string[];
  fillerWords: string[];
  synonyms: Record<string, string>;
  apps: Record<string, string>;
  browser?: string;
  sites?: Record<string, Site>;
  hotkey?: string;
  commands: Command[];
  macros: Record<string, string[]>;
}

export type Action =
  | { kind: 'openApp'; app: string }
  | { kind: 'quitApp'; app: string }
  | { kind: 'hideApp'; app: string }
  | { kind: 'previousApp' }
  | { kind: 'openURL'; url: string }
  | { kind: 'chromeProfile'; profile: string }
  | { kind: 'keys'; keys: string }
  | { kind: 'type'; text: string }
  | { kind: 'scroll'; direction: string; amount: number }
  | { kind: 'media'; key: string }
  | { kind: 'wait'; ms: number }
  | { kind: 'help' }
  | { kind: 'menu'; app: string; path: string[] } // app, title path: ("Google Chrome", ["Tab", "Duplicate Tab"])
  | { kind: 'click'; target: string } // a visible element by name, normalised as in rule 3, or a badge number ("12")
  | { kind: 'numbers'; show: boolean }
  | { kind: 'uploadScreenshot' } // your latest screenshot, chosen in the open file picker
  | { kind: 'pasteScreenshot' } // your latest screenshot, pasted; the clipboard is put back after
  | { kind: 'copyLink'; target: string } // a visible link's address to the clipboard, found like click
  // Text in the focused text field, as spoken: select it (nearest before the caret), then delete, cut, copy or just
  // select. Not in a text field: "select" clicks `click` instead ("select Downloads").
  | { kind: 'selectText'; phrase: string; op: string; click: string }
  | { kind: 'playMusic'; query: string } // a song: from your Music library, else the first song Apple Music finds
  | { kind: 'openFile'; name: string; folder: boolean; reveal: boolean }
  | { kind: 'listen'; on: boolean }
  | { kind: 'dictate' }
  | { kind: 'notConfigured'; note: string };

export interface Step {
  id: string;
  say: string;
  actions: Action[];
  /** Which part of the sentence made this step, counting from 0, and that part as you said it (readback.ts).
   *  A macro's steps share one part. */
  part: number;
  said: string;
  slots: Record<string, string>;
  freeKey?: string; // slot holding free text, for rule 7
}

export type Plan =
  | { kind: 'notForPilot' } // no trigger word: leave the text alone
  | { kind: 'run'; steps: Step[] }
  | { kind: 'unmatched'; segment: string; suggestion?: string }
  | { kind: 'teach'; phrase?: string; commands: string[] } // rule 1b; no phrase = "teach that" (the last miss)
  | { kind: 'forget'; phrase: string };

/** Runtime slot values, e.g. { profile: [["Alex Kim", "Profile 2"], ...] }. Earlier entries win ties. */
export type SlotValues = Record<string, [key: string, value: string][]>;

/** A word: as matched, and as spoken. `slot`: the name in "{name}", undefined for a real word. */
interface Tok {
  norm: string;
  raw: string;
  filler: boolean;
  slot?: string;
}
interface Ctx {
  app?: string;
  explicit: boolean; // the current app was chosen by this chain (not just whatever happened to be in front)
}
type Chain = { steps: Step[] } | { miss: { segment: string; app?: string } };

const BUILTIN_SLOTS = new Set(['app', 'site', 'n', 'url']);
const graphemes = new Intl.Segmenter();
/** The letters and numbers of `s`, accents and vowel signs included, as Swift's Character sees them ("é", "नि"), plus `also`. */
const letters = (s: string, also = '') =>
  // eslint-disable-next-line no-control-regex
  /^[\x00-\x7f]*$/.test(s)
    ? [...s].filter((c) => /[a-z0-9]/i.test(c) || c === also).join('')
    : Array.from(graphemes.segment(s), (g) => g.segment)
        .filter((g) => /^[\p{Alphabetic}\p{N}]/u.test(g) || g === also)
        .join('');
const compact = (s: string) => letters(s.toLowerCase());
const words = (s: string) =>
  s
    .split(/\s+/)
    .map((w) => letters(w.toLowerCase(), '`'))
    .filter(Boolean);
/** `items` by their key; where two come out the same, the first one keeps it. */
const index = <T>(items: [string, T][], key: (name: string) => string) => {
  const out = new Map<string, T>();
  for (const [name, value] of items) {
    const k = key(name);
    if (k && !out.has(k)) out.set(k, value); // a name with no letters can't be said
  }
  return out;
};
const byName = <T>(o: Record<string, T> = {}) =>
  Object.entries(o).sort(([a], [b]) => (a < b ? -1 : 1));
/** Swift's Int(s): optional sign and ASCII digits only. */
const int = (s: string) => (/^[+-]?\d+$/.test(s) ? parseInt(s, 10) : undefined);

/** One way to say a command, ready to match. */
interface Phrase {
  cmd: Command;
  pattern: Tok[];
  words: string[]; // its command words: the more there are, the more specific it is (rule 5)
}

export class Brain {
  readonly config: Config;
  /** Title paths of a running app's enabled menu items, e.g. [["File", "Export as PDF…"]] (rule 8). */
  menuItems?: (app: string) => string[][];
  private readonly installedApps: string[];
  private readonly slotValues: SlotValues;
  private allowTypos = true; // plan()'s options, for the length of one call
  private readMenus = true;
  private readonly typoCache = new Map<string, string | undefined>();

  // Everything a plan looks up is worked out once, in the constructor, so a plan only reads it.
  private readonly phrases: Phrase[]; // most command words first (rule 5)
  private readonly scoped = new Map<string, Phrase[]>(); // the same, for one app's own commands
  private readonly global: Phrase[]; // and for the ones that work anywhere
  private readonly macros: Map<string, string[]>; // by normalised name
  private readonly synonyms = new Map<string, { from: string[]; to: string[] }[]>(); // by first word, longest first
  private readonly fillers = new Map<string, string[][]>(); // by first word, longest first
  private readonly apps: Map<string, string>; // compact name → app
  private readonly appNames: [name: string, app: string][]; // compact, for typos
  private readonly appAliasNames: [name: string, app: string][];
  private readonly sites: Map<string, string>; // compact name → its key in config.sites
  private readonly named: Map<string, [name: string, value: string][]>; // slotValues with compact names
  private readonly trigger: RegExp;

  /** `appAliases`: other names apps go by, e.g. { "OBS Studio": "OBS" } (display name → .app file name). */
  constructor(
    config: Config,
    installedApps: string[] = [],
    appAliases: Record<string, string> = {},
    slotValues: SlotValues = {},
  ) {
    this.config = config;
    this.installedApps = installedApps;
    this.slotValues = slotValues;
    const add = <T>(map: Map<string, T[]>, key: string, value: T) =>
      map.set(key, [...(map.get(key) ?? []), value]);
    Object.entries(config.synonyms)
      .map(([from, to]) => ({ from: words(from), to: words(to) }))
      .filter((s) => s.from.length)
      .sort((a, b) => b.from.length - a.from.length)
      .forEach((s) => add(this.synonyms, s.from[0], s));
    config.fillerWords
      .map(words)
      .filter((f) => f.length)
      .sort((a, b) => b.length - a.length)
      .forEach((f) => add(this.fillers, f[0], f));
    const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const triggers = [...config.triggerWords]
      .sort((a, b) => b.length - a.length)
      .map((t) => t.split(' ').filter(Boolean).map(escape).join('[\\s,.!:]+'));
    this.trigger = new RegExp(`^[\\s"'“]*(?:${triggers.join('|')})\\b[\\s,.!:;-]*`, 'i');

    this.phrases = config.commands
      .flatMap((cmd) =>
        cmd.phrases.map((phrase): Phrase => {
          const pattern = this.canon(this.tokenize(phrase)).filter((t) => !t.filler);
          const own = pattern.filter((t) => t.slot === undefined);
          return { cmd, pattern, words: own.map((t) => t.norm) };
        }),
      )
      .sort((a, b) => b.words.length - a.words.length); // stable: JSON order breaks ties
    this.global = this.phrases.filter((p) => p.cmd.app === undefined);
    for (const p of this.phrases) if (p.cmd.app !== undefined) add(this.scoped, p.cmd.app, p);

    const aliases = byName(config.apps);
    const same = (name: string): [string, string] => [name, name];
    const shown = [...installedApps.map(same), ...byName(appAliases)];
    this.apps = index([...aliases, ...shown, ...aliases.map(([, app]) => same(app))], compact);
    this.appNames = shown.map(([name, app]) => [compact(name), app]);
    this.appAliasNames = aliases.map(([name, app]) => [compact(name), app]);
    this.sites = index(
      byName(config.sites).map(([name]) => same(name)),
      compact,
    );
    this.macros = index(byName(config.macros), (name) => this.key(this.canon(this.tokenize(name))));
    this.named = new Map(
      Object.entries(slotValues).map(([slot, values]) => [
        slot,
        values.map(([name, value]) => [compact(name), value]),
      ]),
    );
  }

  /** Text after the trigger word, or undefined if the text isn't addressed to Pilot. */
  stripTrigger(text: string): string | undefined {
    const m = this.trigger.exec(text);
    return m ? text.slice(m[0].length) : undefined;
  }

  /**
   * `typos: false` skips typo-tolerant app names (step 6e), e.g. to ask whether a phrase is already taken.
   * `menus: false` skips menu items (rule 8), so nothing reads the screen.
   */
  plan(
    text: string,
    frontmostApp?: string,
    { requireTrigger = true, typos = true, menus = true } = {},
  ): Plan {
    this.allowTypos = typos;
    this.readMenus = menus;
    try {
      let body = text;
      const rest = this.stripTrigger(text);
      if (rest !== undefined) body = rest;
      else if (requireTrigger) return { kind: 'notForPilot' };
      const teaching = this.teaching(body);
      if (teaching) return teaching;
      const r = this.planChain(body, frontmostApp, false, 0);
      if ('miss' in r) {
        return {
          kind: 'unmatched',
          segment: r.miss.segment,
          suggestion: this.suggest(r.miss.segment, r.miss.app),
        };
      }
      return r.steps.length
        ? { kind: 'run', steps: r.steps }
        : { kind: 'unmatched', segment: body.trim() };
    } finally {
      this.allowTypos = true;
      this.readMenus = true;
    }
  }

  /** Wake word: Wispr's text is the whole command (Pilot never runs its own recognizer's words). Wispr may have
   *  caught the name too ("Pilot, open Chrome"): that's dropped. */
  wakeCommand(wispr: string): string {
    return this.stripTrigger(wispr) ?? wispr;
  }

  /** Every phrase with its slots filled in by example values, plus macro names: the contexts the name "Pilot" comes in, so the recognizer hears it reliably. */
  trainingPhrases(): string[] {
    const examples: Record<string, string[]> = {
      app: [...new Set([...Object.keys(this.config.apps), ...this.installedApps])],
      site: Object.keys(this.config.sites ?? {}),
      n: ['1', '2', '3', 'one', 'two', 'three', 'last'],
      url: ['docker.com', 'github.com'],
      query: ['docker networking', 'lofi beats', 'the weather'],
      text: ['hello how are you'],
      target: [
        'sign in',
        'send',
        'downloads',
        'settings',
        ...Array.from({ length: 30 }, (_, i) => String(i + 1)),
      ],
    };
    for (const [slot, values] of Object.entries(this.slotValues))
      examples[slot] = values.map(([k]) => k);
    const out = new Set(Object.keys(this.config.macros));
    for (const phrase of this.config.commands.flatMap((c) => c.phrases)) {
      let filled = [phrase];
      for (const [slot, values] of Object.entries(examples)) {
        if (!phrase.includes(`{${slot}}`)) continue;
        filled = filled.flatMap((p) => values.map((v) => p.replaceAll(`{${slot}}`, v)));
      }
      for (const f of filled) if (!f.includes('{')) out.add(f);
    }
    return [...out].sort();
  }

  /** Rule 1b, on the raw text so commas stay inside: "when I say X, do A, B", "teach that: A", "that means A", "forget X". */
  private teaching(body: string): Plan | undefined {
    const s = body.trim();
    const clean = (t: string) => t.replace(/^[\s"“”'‘’.,:;!?]+|[\s"“”'‘’.,:;!?]+$/g, '');
    const commands = (t: string) =>
      this.segments(t).filter((seg) => this.key(this.canon(this.tokenize(seg))));
    let g = /^when i say\s+(.+?)[\s,]*\b(?:do|run)\b[\s:,]*(.+)$/i.exec(s);
    if (g) return { kind: 'teach', phrase: clean(g[1]), commands: commands(g[2]) };
    g = /^(?:teach that|that means)\b[\s:,-]*(.+)$/i.exec(s);
    if (g) return { kind: 'teach', commands: commands(g[1]) };
    g = /^forget\s+(.+)$/i.exec(s);
    if (g) return { kind: 'forget', phrase: clean(g[1]) };
    return undefined;
  }

  // MARK: chain

  /** Rule 2's split, without the "and" retry. */
  segments(text: string): string[] {
    return text
      .replace(/[,;!?]+|\.(?=\s|$)|\band then\b|\bthen\b/gi, '\u0001')
      .split('\u0001')
      .map((s) => s.trim())
      .filter(Boolean);
  }

  private planChain(
    text: string,
    app: string | undefined,
    explicit: boolean,
    depth: number,
  ): Chain {
    const ctx: Ctx = { app, explicit };
    const steps: Step[] = [];
    const lastFree = () =>
      steps.length && steps[steps.length - 1].freeKey !== undefined ? steps.length - 1 : undefined;
    let freeIndex: number | undefined;
    let part = 0;
    const add = (made: Step[], said: string) => {
      // one part of the sentence and the steps it makes
      steps.push(...made.map((s) => ({ ...s, part, said })));
      part++;
    };
    for (const seg of this.segments(text)) {
      const said = this.key(this.canon(this.tokenize(seg)));
      if (!said) continue; // "um,"
      const bare = /^and\s+([\s\S]+)$/i.exec(seg)?.[1];
      const s =
        this.planSegment(seg, ctx, depth) ??
        (bare === undefined ? undefined : this.planSegment(bare, ctx, depth));
      if (s) {
        add(s, seg);
        freeIndex = lastFree();
        continue;
      }
      if (/\band\b/i.test(seg)) {
        const parts = seg.split(' and ').map((p) => p.trim());
        const tmp: Ctx = { ...ctx };
        const sub: Step[][] = [];
        let ok = !parts.includes('');
        for (const p of parts) {
          if (!ok) break;
          const r = this.planSegment(p, tmp, depth);
          if (r) sub.push(r);
          else ok = false;
        }
        if (ok) {
          sub.forEach((r, i) => add(r, (i ? 'and ' : '') + parts[i]));
          Object.assign(ctx, tmp);
          freeIndex = lastFree();
          continue;
        }
      }
      const prev = freeIndex !== undefined ? steps[freeIndex] : undefined;
      const freeKey = prev?.freeKey;
      const cmd = prev && this.config.commands.find((c) => c.id === prev.id);
      if (freeIndex !== undefined && prev && freeKey !== undefined && cmd) {
        // rule 7
        const slots = { ...prev.slots, [freeKey]: (prev.slots[freeKey] ?? '') + ', ' + seg };
        const lead: Action[] = [];
        for (const a of prev.actions) {
          if (a.kind !== 'openApp') break;
          lead.push(a);
        }
        const merged = this.makeStep(cmd, slots);
        if (merged.actions[0]?.kind !== 'openApp') merged.actions.unshift(...lead);
        steps[freeIndex] = { ...merged, part: prev.part, said: `${prev.said}, ${seg}` };
        continue;
      }
      const menuApp = ctx.app; // rule 8
      const path =
        this.readMenus && menuApp !== undefined
          ? this.menuItems?.(menuApp).find((p) => this.normalize(p[p.length - 1] ?? '') === said)
          : undefined;
      if (menuApp !== undefined && path) {
        const actions: Action[] = [{ kind: 'menu', app: menuApp, path }];
        add([{ id: 'menu', say: path.join(' › '), actions, part, said: seg, slots: {} }], seg);
        freeIndex = undefined;
        continue;
      }
      return { miss: { segment: seg, app: ctx.app } };
    }
    return { steps };
  }

  private planSegment(seg: string, ctx: Ctx, depth: number): Step[] | undefined {
    const toks = this.canon(this.tokenize(seg));
    // a. macro
    const lines = depth < 3 ? this.macros.get(this.key(toks)) : undefined;
    if (lines) {
      const out: Step[] = [];
      for (const line of lines) {
        const r = this.planChain(line, ctx.app, ctx.explicit, depth + 1);
        if ('miss' in r) return undefined;
        for (const step of r.steps) {
          const a = this.contextApp(step);
          if (a !== undefined) Object.assign(ctx, { app: a, explicit: true });
        }
        out.push(...r.steps);
      }
      return out;
    }
    const done = (step: Step) => {
      const a = this.contextApp(step);
      if (a !== undefined) Object.assign(ctx, { app: a, explicit: true });
      return [step];
    };
    // b. exact; inside an app the chain switched to, prefer commands that stay there (rule 5)
    const current = ctx.app;
    if (ctx.explicit && current !== undefined) {
      const step = this.match(toks, current, false, (s) => this.stays(s, current));
      if (step) return done(step);
    }
    const exact = this.match(toks, current, false);
    if (exact) return done(exact);
    // c. "... in chrome"
    const ws = seg.split(' ').filter(Boolean);
    const i = ws.findLastIndex((w) => ['in', 'on'].includes(w.toLowerCase()));
    if (i > 0 && i < ws.length - 1) {
      const target = this.resolveApp(ws.slice(i + 1).join(' '), this.allowTypos);
      if (target !== undefined) {
        const step = this.match(
          this.canon(this.tokenize(ws.slice(0, i).join(' '))),
          target,
          false,
          (s) => this.stays(s, target),
        );
        if (step) return done(this.inApp(step, target));
      }
    }
    // d. app named anywhere: "open a new chrome tab", "close the claude sidebar"
    if (ws.length > 1) {
      for (let len = Math.min(3, ws.length - 1); len >= 1; len--) {
        for (let start = 0; start <= ws.length - len; start++) {
          const target = this.resolveApp(ws.slice(start, start + len).join(' '), false);
          if (target === undefined) continue;
          const rest = [...ws];
          rest.splice(start, len);
          if (
            start > 0 &&
            ['in', 'on', 'using', 'with', 'from', 'of', 'inside'].includes(
              rest[start - 1].toLowerCase(),
            )
          ) {
            rest.splice(start - 1, 1);
          }
          const step = this.match(this.canon(this.tokenize(rest.join(' '))), target, false, (s) =>
            this.stays(s, target),
          );
          if (step) return done(this.inApp(step, target));
        }
      }
    }
    // e. exact, allowing typos in app names
    if (this.allowTypos) {
      const step = this.match(toks, current, true);
      if (step) return done(step);
    }
    return undefined;
  }

  /** A command aimed at an app ("search X in WhatsApp") must not switch to a different app (Chrome). */
  private stays(step: Step, target: string): boolean {
    const browser = this.config.browser ?? 'Google Chrome';
    return step.actions.every(
      (a) =>
        !(a.kind === 'openApp' && a.app !== target) &&
        !((a.kind === 'openURL' || a.kind === 'chromeProfile') && target !== browser),
    );
  }

  /** Make sure the step runs in `target`: switch to it first unless the step already does. */
  private inApp(step: Step, target: string): Step {
    const first = step.actions[0]?.kind;
    if (first && ['openApp', 'quitApp', 'hideApp', 'openURL', 'chromeProfile'].includes(first))
      return step;
    return { ...step, actions: [{ kind: 'openApp', app: target }, ...step.actions] };
  }

  /** Which app is in front after this step, for scoping the next command in a chain. */
  private contextApp(step: Step): string | undefined {
    const browser = this.config.browser ?? 'Google Chrome';
    let app: string | undefined;
    for (const a of step.actions) {
      if (a.kind === 'openApp') app = a.app;
      else if (a.kind === 'openURL' && a.url.startsWith('http'))
        app = browser; // not Settings or dict: links
      else if (a.kind === 'chromeProfile') app = browser;
    }
    return app;
  }

  // MARK: matching

  private match(
    toks: Tok[],
    app: string | undefined,
    fuzzy: boolean,
    accept: (s: Step) => boolean = () => true,
  ): Step | undefined {
    const scoped = app === undefined ? undefined : this.scoped.get(app);
    for (const list of [scoped ?? [], this.global]) {
      for (const p of list) {
        const slots = this.bind(p.pattern, toks, fuzzy && p.cmd.action.type !== 'quitApp');
        if (!slots) continue;
        const step = this.makeStep(p.cmd, slots);
        if (accept(step)) return step;
      }
    }
    return undefined;
  }

  private isFree(slot: string) {
    return !BUILTIN_SLOTS.has(slot) && this.slotValues[slot] === undefined;
  }

  /** Slot values if the pattern matches the whole token list. */
  private bind(pattern: Tok[], toks: Tok[], fuzzy: boolean): Record<string, string> | undefined {
    const skipFillers = (ti: number) => {
      while (ti < toks.length && toks[ti].filler) ti++;
      return ti;
    };
    /** Can the pattern go on from token `ti`? A command word has to be right there; at the pattern's end, nothing may
     *  be left. Asked before anything is worked out for a slot, which is what keeps a plan fast. */
    const fits = (pi: number, ti: number) => {
      if (pi === pattern.length) return skipFillers(ti) === toks.length;
      if (pattern[pi].slot !== undefined) return true;
      return toks[skipFillers(ti)]?.norm === pattern[pi].norm;
    };
    const go = (
      pi: number,
      ti: number,
      acc: Record<string, string>,
    ): Record<string, string> | undefined => {
      if (!fits(pi, ti)) return undefined;
      if (pi === pattern.length) return acc;
      const name = pattern[pi].slot;
      if (name === undefined) return go(pi + 1, skipFillers(ti) + 1, acc);
      const free = this.isFree(name);
      const from = free ? ti : skipFillers(ti); // "open the youtube"
      for (let end = toks.length; end > from; end--) {
        // longest span first
        if (!fits(pi + 1, end)) continue;
        const span = toks.slice(from, end);
        if (free && span.every((t) => t.filler)) continue; // "search this": no text, only a filler
        const raw = span
          .map((t) => t.raw)
          .filter(Boolean)
          .join(' ')
          .trim();
        const value = raw ? this.resolveSlot(name, raw, fuzzy) : undefined;
        if (value === undefined) continue;
        const r = go(pi + 1, end, { ...acc, [name]: value });
        if (r) return r;
      }
      return undefined;
    };
    return go(0, 0, {});
  }

  private resolveSlot(name: string, raw: string, fuzzy: boolean): string | undefined {
    switch (name) {
      case 'app':
        return this.resolveApp(raw, fuzzy);
      case 'site':
        return this.sites.get(compact(raw));
      case 'n':
        return number(raw);
      case 'url': {
        const r = raw.replace(/^[.,]+|[.,]+$/g, '');
        return /^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+(\/\S*)?$/.test(r) ? r : undefined;
      }
    }
    const values = this.named.get(name);
    if (values) return this.resolveNamed(raw, values, fuzzy);
    // free text mustn't swallow a trailing "in chrome" / "on youtube" (rule 6b)
    const tail = fuzzy ? undefined : /\s(?:in|on)\s+(.+)$/i.exec(raw)?.[1];
    if (tail !== undefined && (this.resolveApp(tail, false) ?? this.sites.get(compact(tail))))
      return undefined;
    return raw;
  }

  /** Exact (earlier entries win), then unique prefix, then (fuzzy pass) 1–2 typos. */
  private resolveNamed(
    raw: string,
    values: [string, string][],
    fuzzy: boolean,
  ): string | undefined {
    const s = compact(raw);
    if (!s) return undefined;
    const hit = values.find(([name]) => name === s);
    if (hit) return hit[1];
    const prefixed = new Set(values.filter(([name]) => name.startsWith(s)).map(([, v]) => v));
    if (prefixed.size === 1 && s.length >= 3) return [...prefixed][0];
    if (!fuzzy) return undefined;
    const close = values.filter(([name]) => typos(name, s) !== undefined);
    return new Set(close.map(([, v]) => v)).size === 1 ? close[0][1] : undefined;
  }

  private makeStep(cmd: Command, slots: Record<string, string>): Step {
    const fill = (s: string, encode = false) =>
      Object.entries(slots).reduce(
        (out, [k, v]) => out.replaceAll(`{${k}}`, encode ? percentEncode(v) : v),
        s,
      );
    const a = cmd.action;
    let actions: Action[];
    switch (a.type) {
      case 'openApp':
        actions = [{ kind: 'openApp', app: slots.app ?? cmd.app ?? '' }];
        break;
      case 'quitApp':
        actions = [{ kind: 'quitApp', app: slots.app ?? '' }];
        break;
      case 'hideApp':
        actions = [{ kind: 'hideApp', app: slots.app ?? cmd.app ?? '' }];
        break;
      case 'previousApp':
        actions = [{ kind: 'previousApp' }];
        break;
      case 'chromeProfile':
        actions = [{ kind: 'chromeProfile', profile: slots.profile ?? '' }];
        break;
      case 'help':
        actions = [{ kind: 'help' }];
        break;
      case 'click': {
        actions = [{ kind: 'click', target: this.target(slots.target ?? '') }];
        break;
      }
      case 'copyLink': {
        actions = [{ kind: 'copyLink', target: this.target(slots.target ?? '') }];
        break;
      }
      case 'selectText': {
        const raw = slots.phrase ?? '';
        actions = [
          { kind: 'selectText', phrase: raw, op: a.op ?? 'select', click: this.target(raw) },
        ];
        break;
      }
      case 'showNumbers':
      case 'hideNumbers':
        actions = [{ kind: 'numbers', show: a.type === 'showNumbers' }];
        break;
      case 'playMusic':
        actions = [{ kind: 'playMusic', query: slots.query ?? '' }];
        break;
      case 'pasteScreenshot':
        actions = [{ kind: 'pasteScreenshot' }];
        break;
      case 'uploadScreenshot':
        actions = [{ kind: 'uploadScreenshot' }];
        break;
      case 'startListening':
      case 'stopListening':
        actions = [{ kind: 'listen', on: a.type === 'startListening' }];
        break;
      case 'dictate':
        actions = [{ kind: 'dictate' }];
        break;
      case 'openFile': {
        const name = this.canon(this.tokenize(slots.query ?? '')); // "my resume" → "resume"
        while (name[0]?.filler) name.shift();
        while (name[name.length - 1]?.filler) name.pop();
        actions = [
          {
            kind: 'openFile',
            name:
              slots.folder ??
              name
                .map((t) => t.raw)
                .filter(Boolean)
                .join(' '),
            folder: a.folder ?? slots.folder !== undefined,
            reveal: a.reveal ?? false,
          },
        ];
        break;
      }
      case 'media':
        actions = [{ kind: 'media', key: a.key ?? 'play' }];
        break;
      case 'scroll':
        actions = [{ kind: 'scroll', direction: a.direction ?? 'down', amount: a.amount ?? 6 }];
        break;
      case 'type':
        actions = [{ kind: 'type', text: fill(a.text ?? '') }];
        break;
      case 'openURL': {
        const site = slots.site !== undefined ? this.config.sites?.[slots.site] : undefined;
        if (a.url !== undefined) actions = [{ kind: 'openURL', url: fill(a.url, true) }];
        else if (site && slots.query !== undefined && site.search !== undefined)
          actions = [{ kind: 'openURL', url: fill(site.search, true) }];
        else if (site) actions = [{ kind: 'openURL', url: site.url }];
        else if (slots.url !== undefined)
          actions = [
            {
              kind: 'openURL',
              url: slots.url.includes('://') ? slots.url : 'https://' + slots.url,
            },
          ];
        else actions = [{ kind: 'notConfigured', note: `no URL for ${cmd.id}` }];
        break;
      }
      case 'keys': {
        const k = fill(a.keys ?? 'TODO');
        const one: Action = k.toUpperCase().startsWith('TODO')
          ? { kind: 'notConfigured', note: a.note ?? cmd.id }
          : { kind: 'keys', keys: k };
        actions = Array.from({ length: a.repeat ? Number(slots.n) || 1 : 1 }, () => one);
        break;
      }
      case 'sequence':
        actions = (a.steps ?? []).map((s): Action => {
          if (s.startsWith('type:')) return { kind: 'type', text: fill(s.slice(5)) };
          if (s.startsWith('wait:')) return { kind: 'wait', ms: int(s.slice(5)) ?? 100 };
          if (s.startsWith('open:')) return { kind: 'openApp', app: s.slice(5) };
          if (s.startsWith('url:')) return { kind: 'openURL', url: fill(s.slice(4), true) };
          return s.toUpperCase().startsWith('TODO')
            ? { kind: 'notConfigured', note: a.note ?? cmd.id }
            : { kind: 'keys', keys: fill(s) };
        });
        break;
      default:
        actions = [{ kind: 'notConfigured', note: `unknown action type ${a.type}` }];
    }
    let say = cmd.say ?? cmd.id;
    for (const [k, v] of Object.entries(slots)) {
      say = say.replaceAll(
        `{${k}}`,
        this.slotValues[k]?.find(([, value]) => value === v)?.[0] ?? v,
      ); // spoken name, not a path
    }
    return {
      id: cmd.id,
      say,
      actions,
      part: 0, // planChain says which part of the sentence it was
      said: '',
      slots,
      freeKey: Object.keys(slots).find((k) => this.isFree(k)),
    };
  }

  /** click's target: a badge number ("twenty-one" → "21") or the name, normalised as in rule 3. */
  private target(raw: string): string {
    const n = spokenNumber(this.normalize(raw.replaceAll('-', ' ')));
    return n !== undefined ? String(n) : this.normalize(raw);
  }

  /** For "Didn't catch": the phrase sharing the most words with what was said. */
  private suggest(segment: string, app?: string): string | undefined {
    const said = new Set(
      this.canon(this.tokenize(segment))
        .filter((t) => !t.filler)
        .map((t) => t.norm),
    );
    // of equals, the one that needs the fewest words (or a number) you didn't say
    let best: { phrase: string; score: number; extra: number } | undefined;
    for (const p of this.phrases) {
      if (p.cmd.app !== undefined && p.cmd.app !== app) continue;
      const score = p.words.reduce((n, w) => (said.has(w) ? n + 1 : n), 0);
      const extra = p.words.length - score + (p.pattern.some((t) => t.norm === '{n}') ? 1 : 0);
      if (score && (!best || score > best.score || (score === best.score && extra < best.extra)))
        best = { phrase: p.cmd.phrases[0] ?? '', score, extra };
    }
    return best?.phrase;
  }

  // MARK: readback (Readback.swift)

  /** How to show `text`, given the plan the Brain made of it. */
  readback(text: string, plan: Plan): Part[] {
    const body = this.stripTrigger(text) ?? text;
    switch (plan.kind) {
      case 'notForPilot':
        return [];
      case 'run': {
        const parts: Part[] = [];
        plan.steps.forEach((step, i) => {
          if (i > 0 && plan.steps[i - 1].part === step.part) return;
          const next = plan.steps.findIndex((s, k) => k > i && s.part !== step.part);
          const words = this.words(step.said, this.freeText(step), i === 0);
          parts.push({ words, steps: [i, next < 0 ? plan.steps.length : next], missed: false });
        });
        return parts;
      }
      case 'unmatched': {
        const said = this.segments(body).filter((s) => this.key(this.canon(this.tokenize(s))));
        // only small words ("thank you"): still show what was heard
        return (said.length || !plan.segment ? said : [plan.segment]).map((seg, i) => ({
          words: this.words(seg, undefined, i === 0),
          steps: [0, 0],
          missed: seg === plan.segment,
        }));
      }
      default: {
        // teach, forget: one part, because the commas belong to what's being taught
        const words = body.trim().split(' ').filter(Boolean);
        return words.length
          ? [{ words: words.map((w) => ({ text: w, used: true })), steps: [0, 0], missed: false }]
          : [];
      }
    }
  }

  /** Text that's typed or searched for exactly as spoken: its small words count too ("search for the best pizza"). */
  private freeText(step: Step): string | undefined {
    // matched like a command: "the Send button" is "send button"
    if (step.actions.some((a) => a.kind === 'click' || a.kind === 'copyLink')) return undefined;
    return step.freeKey === undefined ? undefined : step.slots[step.freeKey];
  }

  private words(said: string, free: string | undefined, first: boolean): Word[] {
    const toks = this.canon(this.tokenize(said));
    const kept = free === undefined ? undefined : span(free, toks);
    return toks.flatMap((t, i) => {
      if (!t.raw) return []; // the second half of a synonym: "look up" → "search for"
      const joint = i === 0 && !first && t.norm === 'and';
      const inFree = kept !== undefined && i >= kept[0] && i < kept[1];
      return [{ text: t.raw, used: inFree || !(t.filler || joint) }];
    });
  }

  // MARK: apps

  /** Alias → exact installed name → (fuzzy only) unique prefix → closest name within 1–2 typos. */
  resolveApp(spoken: string, fuzzy: boolean): string | undefined {
    const s = compact(spoken);
    const exact = this.apps.get(s);
    if (exact !== undefined || !fuzzy || s.length < 3) return exact;
    if (this.typoCache.has(s)) return this.typoCache.get(s);
    const prefixed = new Set(this.appNames.filter(([n]) => n.startsWith(s)).map(([, app]) => app));
    let result = prefixed.size === 1 ? [...prefixed][0] : undefined;
    if (result === undefined) {
      const near = [...this.appNames, ...this.appAliasNames].flatMap(([name, app]) => {
        const n = typos(name, s);
        return n === undefined ? [] : [{ app, n }];
      });
      const fewest = Math.min(...near.map((x) => x.n));
      const closest = new Set(near.filter((x) => x.n === fewest).map((x) => x.app));
      if (closest.size === 1) result = [...closest][0];
    }
    this.typoCache.set(s, result);
    return result;
  }

  // MARK: text

  private tokenize(s: string): Tok[] {
    return s.split(/\s+/).flatMap((word): Tok[] => {
      const raw = word.replace(/^[.,;:!?"“”'()]+|[.,;:!?"“”'()]+$/g, '');
      const lower = raw.toLowerCase();
      if (raw.startsWith('{'))
        return [{ norm: lower, raw, filler: false, slot: lower.slice(1, -1) }];
      const norm = letters(lower, '`');
      return norm ? [{ norm, raw, filler: false }] : [];
    });
  }

  /** Replace synonyms (longest first) and mark filler words. Raw text is kept for slots. */
  private canon(toks: Tok[]): Tok[] {
    const out: Tok[] = [];
    let i = 0;
    const next = (ws: string[]) => ws.every((w, k) => toks[i + k]?.norm === w);
    while (i < toks.length) {
      const t = toks[i];
      const word = t.slot === undefined;
      const synonym = word ? this.synonyms.get(t.norm)?.find((s) => next(s.from)) : undefined;
      const filler = word && !synonym ? this.fillers.get(t.norm)?.find(next) : undefined;
      if (synonym) {
        const raw = toks
          .slice(i, i + synonym.from.length)
          .map((x) => x.raw)
          .join(' ');
        out.push(
          ...synonym.to.map((norm, k) => ({ norm, raw: k === 0 ? raw : '', filler: false })),
        );
        i += synonym.from.length;
      } else if (filler) {
        out.push(...toks.slice(i, i + filler.length).map((x) => ({ ...x, filler: true })));
        i += filler.length;
      } else {
        out.push(t);
        i++;
      }
    }
    return out;
  }

  private key(toks: Tok[]): string {
    return toks
      .filter((t) => !t.filler)
      .map((t) => t.norm)
      .join(' ');
  }

  /** Rule 3 for any text: "Export as PDF…" → "export as pdf". */
  normalize(s: string): string {
    return this.key(this.canon(this.tokenize(s.replaceAll('&', ' and '))));
  }
}

/** Which tokens spell `text`, ignoring punctuation. */
function span(text: string, toks: Tok[]): [number, number] | undefined {
  const want = compact(text);
  for (let start = 0; start < toks.length; start++) {
    let got = '';
    for (let end = start; end < toks.length; end++) {
      got += compact(toks[end].raw);
      if (got === want) return [start, end + 1];
      if (!want.startsWith(got)) break;
    }
  }
  return undefined;
}

function number(raw: string): string | undefined {
  // prettier-ignore
  const words: Record<string, number> = {
    one: 1, two: 2, three: 3, four: 4, five: 5, six: 6, seven: 7, eight: 8, nine: 9,
    first: 1, second: 2, third: 3, fourth: 4, fifth: 5, sixth: 6, seventh: 7, eighth: 8, ninth: 9,
    '1st': 1, '2nd': 2, '3rd': 3, '4th': 4, '5th': 5, '6th': 6, '7th': 7, '8th': 8, '9th': 9, last: 9,
  };
  const w = raw.toLowerCase().replace(/^\p{P}+|\p{P}+$/gu, '');
  const n = int(w);
  if (n !== undefined && n >= 1 && n <= 9) return String(n);
  return Object.hasOwn(words, w) ? String(words[w]) : undefined;
}

/** Badge numbers for click: "12", "twelve", "twenty one", "a hundred and five" (normalised text). */
function spokenNumber(t: string): number | undefined {
  // prettier-ignore
  const units = ['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'eleven', 'twelve',
    'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen'];
  const tens = ['twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];
  const ws = t.split(' ').filter((w) => w && w !== 'and');
  if (ws.length === 1 && int(ws[0]) !== undefined) return int(ws[0]);
  let n = 0;
  for (const w of ws) {
    if (units.includes(w)) n += units.indexOf(w);
    else if (tens.includes(w)) n += (tens.indexOf(w) + 2) * 10;
    else if (w === 'hundred') n = Math.max(n, 1) * 100;
    else return undefined;
  }
  return ws.length ? n : undefined;
}

/** Foundation's addingPercentEncoding(withAllowedCharacters: .alphanumerics): only ASCII letters and digits stay. */
const percentEncode = (s: string) =>
  Array.from(new TextEncoder().encode(s), (b) =>
    /[a-z0-9]/i.test(String.fromCharCode(b))
      ? String.fromCharCode(b)
      : '%' + b.toString(16).toUpperCase().padStart(2, '0'),
  ).join('');

/** How many typos `said` is away from `name`: undefined if more than allowed (1, or 2 from 8 letters on). */
function typos(name: string, said: string): number | undefined {
  const most = said.length >= 8 ? 2 : 1;
  if (Math.abs(name.length - said.length) > most) return undefined; // most names stop here
  const n = levenshtein(name, said);
  return n <= most ? n : undefined;
}

export function levenshtein(a: string, b: string): number {
  const x = [...a];
  const y = [...b];
  if (!x.length || !y.length) return Math.max(x.length, y.length);
  const row = Array.from({ length: y.length + 1 }, (_, j) => j);
  for (let i = 1; i <= x.length; i++) {
    let prev = row[0];
    row[0] = i;
    for (let j = 1; j <= y.length; j++) {
      const cur = row[j];
      row[j] = Math.min(row[j] + 1, row[j - 1] + 1, prev + (x[i - 1] === y[j - 1] ? 0 : 1));
      prev = cur;
    }
  }
  return row[y.length];
}
