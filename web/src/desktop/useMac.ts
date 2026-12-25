// The drawn Mac: its state, and what happens when you say something to it. Pilot's real Brain plans the sentence
// (src/brain), sim.ts says what each step does here, and this paces it so you can follow.
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import type { Action, Step } from '../brain/brain';
import { brain, hud, plan as timed } from '../brain/site';
import { sleep, useReducedMotion } from '../hooks';
import { lineFor } from '../voice/line';
import type { Result, Said } from '../voice/Sentence';
import { activate, initial, press, runStep, type Desk } from './sim';

/** The Mac as you find it: Finder open, like a Mac that's in use. */
const START = activate(initial, 'Finder');

export interface Told extends Said {
  text: string;
  ms: number; // the Brain's match time, measured here
  outcome: string; // what came of it, in words (and for screen readers)
}

/** How long a step's actions take to show, so a chain plays out where you can follow it. */
const pause = (a: Action) =>
  ({ openApp: 420, openURL: 460, keys: 240, type: 140, scroll: 380, click: 300, numbers: 240 })[
    a.kind as string
  ] ?? (a.kind === 'wait' ? Math.min(a.ms, 260) : 220);

const without = (text: string) => text.trim().replace(/^pilot[\s,]*/i, '');

/** `show`: commands it plays by itself on a first visit, until you take over. `pace`: how fast they're spoken. */
export function useMac({ show = [], pace = 1.6 }: { show?: string[]; pace?: number } = {}) {
  const [desk, setDesk] = useState(START);
  const deskRef = useRef(desk);
  const [told, setTold] = useState<Told>();
  const [draft, setDraft] = useState('');
  const [busy, setBusy] = useState(false);
  const [ring, setRing] = useState<string>(); // what's being clicked right now
  const [yours, setYours] = useState(!show.length); // you took over: nothing plays by itself again
  const queue = useRef(Promise.resolve());
  const live = useRef(!!show.length); // the show may still act; false the moment you take over
  const still = useReducedMotion();

  const apply = useCallback((d: Desk) => {
    deskRef.current = d;
    setDesk(d);
  }, []);
  const act = useCallback((change: (d: Desk) => Desk) => apply(change(deskRef.current)), [apply]);

  /** Plays a step's actions one at a time (typing shows up letter by letter), then lands on the real result. */
  const playStep = useCallback(
    async (before: Desk, step: Step, over: () => boolean) => {
      const { actions } = step;
      const upTo = (list: Action[]) => apply(runStep(before, { ...step, actions: list }).desk);
      for (const [j, a] of actions.entries()) {
        if (a.kind === 'type' && !still)
          for (let k = 1; k < a.text.length; k += 2) {
            if (over()) return;
            upTo([...actions.slice(0, j), { kind: 'type', text: a.text.slice(0, k) }]);
            await sleep(20);
          }
        if (over()) return;
        upTo(actions.slice(0, j + 1));
        await sleep(still ? 60 : pause(a));
      }
    },
    [apply, still],
  );

  const execute = useCallback(
    async (text: string, aloud: boolean) => {
      const over = () => aloud && !live.current; // a command of the show, after you took over: leave everything be
      if (over()) return;
      const front = deskRef.current.front;
      const { plan, ms } = timed(text, front);
      const parts = brain.readback(text, plan);
      const steps = plan.kind === 'run' ? plan.steps : [];
      const results: Result[] = [];
      const base = { text, parts, steps, ms, outcome: '' };
      const line = aloud && !still ? lineFor(text) : undefined;
      setBusy(true);
      if (line) {
        const t0 = performance.now();
        const at = () => ((performance.now() - t0) / 1000) * pace;
        while (at() < line.seconds) {
          setTold({ ...base, phase: 'speaking', results, voice: { line, at: at() } });
          await new Promise(requestAnimationFrame);
          if (over()) return;
        }
        setTold({ ...base, phase: 'writing', results, voice: { line, at: line.seconds } });
        await sleep(320);
        if (over()) return;
      }
      const voice = line && { line, at: line.seconds };
      const tell = (more: Partial<Told>) =>
        setTold({ ...base, voice, phase: 'doing', results: [...results], ...more });
      if (plan.kind !== 'run') {
        const { ok, text: outcome } = hud(plan, ms);
        tell({ phase: ok ? 'done' : 'missed', outcome: outcome.replace(/ · [^·]*ms$/, '') });
        setBusy(false);
        return;
      }
      const lines: string[] = [];
      tell({});
      await sleep(still ? 0 : 340); // long enough to read what it's about to do
      for (const step of steps) {
        if (over()) return;
        const before = deskRef.current;
        const r = runStep(before, step);
        if (r.hit && !still) {
          setRing(r.hit);
          await sleep(320);
          setRing(undefined);
        }
        if (r.kind === 'done') await playStep(before, step, over);
        if (over()) return;
        apply(r.desk);
        const note = r.kind === 'done' && r.line !== step.say ? r.line : undefined;
        results.push({ kind: r.kind, note, link: r.link });
        lines.push(r.line);
        if (r.kind === 'error') {
          tell({ phase: 'failed', outcome: r.line });
          setBusy(false);
          return;
        }
        tell({});
        if (r.kind === 'mac') await sleep(still ? 60 : 300);
      }
      if (over()) return;
      tell({ phase: 'done', outcome: lines.join(', ') });
      setBusy(false);
    },
    [apply, pace, playStep, still],
  );

  /** Commands run one after another, never on top of each other. */
  const say = useCallback(
    (text: string, aloud = false) => {
      const command = without(text);
      if (!command) return Promise.resolve();
      return (queue.current = queue.current.then(() => execute(command, aloud)));
    },
    [execute],
  );
  const takeOver = useCallback(() => {
    if (!live.current) return;
    live.current = false;
    setYours(true);
    setBusy(false);
    setRing(undefined);
    setTold(undefined);
  }, []);
  const run = useCallback(
    (text: string) => {
      takeOver();
      setDraft('');
      return say(text);
    },
    [say, takeOver],
  );

  // The show, once through, and only while someone can see it (`watch` is set by the page)
  const [watched, setWatched] = useState(false);
  const list = show.join('\n');
  useEffect(() => {
    if (yours || !watched || !list) return;
    let stop = false;
    const play = async () => {
      await sleep(300);
      for (const command of list.split('\n')) {
        if (stop) return;
        await say(command, true);
        await sleep(2300);
      }
      if (!stop) takeOver(); // your turn
    };
    void play();
    return () => {
      stop = true;
    };
  }, [yours, watched, list, say, takeOver]);

  // What you're typing or saying, understood as you go: the Brain is quick enough to plan every keystroke
  const front = desk.front;
  const preview = useMemo((): Told | undefined => {
    const text = without(draft);
    if (!text) return undefined;
    const { plan, ms } = timed(text, front);
    const parts = brain.readback(text, plan).map((p) => ({ ...p, missed: false }));
    const steps = plan.kind === 'run' ? plan.steps : [];
    return { text, parts, steps, ms, results: [], phase: 'draft', outcome: '' };
  }, [draft, front]);

  /** A real mouse click on something in a window. */
  const mousePress = useCallback(
    (id: string) => {
      takeOver();
      const r = press(deskRef.current, id);
      apply(r.desk);
      if (r.link) window.open(r.link, '_blank', 'noopener,noreferrer'); // a real click, so no pop-up blocker
    },
    [apply, takeOver],
  );

  return {
    desk,
    act,
    press: mousePress,
    run,
    ring,
    busy,
    draft,
    setDraft: useCallback(
      (text: string) => {
        takeOver();
        setDraft(text);
      },
      [takeOver],
    ),
    /** What the big sentence shows: a running command first, then what you're typing, then the last thing done. */
    told: busy ? told : (preview ?? told),
    playing: !yours && watched,
    takeOver,
    clear: useCallback(() => setTold(undefined), []),
    watch: setWatched,
  };
}
export type Mac = ReturnType<typeof useMac>;
