import { useEffect, useLayoutEffect, useRef, useState, useSyncExternalStore } from 'react';

const still = matchMedia('(prefers-reduced-motion: reduce)');
export const useReducedMotion = () =>
  useSyncExternalStore(
    (l) => {
      still.addEventListener('change', l);
      return () => still.removeEventListener('change', l);
    },
    () => still.matches,
  );

/** An element's size: at once the first time, then each time it has stopped changing. */
export function useSize<T extends HTMLElement>() {
  const ref = useRef<T>(null);
  const [size, setSize] = useState({ width: 0, height: 0 });
  useLayoutEffect(() => {
    const el = ref.current;
    if (!el) return;
    let settle = 0;
    const read = () => setSize({ width: el.clientWidth, height: el.clientHeight });
    const ro = new ResizeObserver(() => {
      window.clearTimeout(settle);
      settle = window.setTimeout(read, 90);
    });
    read();
    ro.observe(el);
    return () => {
      window.clearTimeout(settle);
      ro.disconnect();
    };
  }, []);
  return [ref, size] as const;
}

/** Lets a box change height smoothly as its content does: the outer element's ref, and its content's. */
export function useSmoothHeight() {
  const outer = useRef<HTMLDivElement>(null);
  const inner = useRef<HTMLDivElement>(null);
  useLayoutEffect(() => {
    const [o, i] = [outer.current, inner.current];
    if (!o || !i) return;
    const ro = new ResizeObserver(() => {
      o.style.height = `${i.offsetHeight}px`;
    });
    ro.observe(i);
    return () => ro.disconnect();
  }, []);
  return [outer, inner] as const;
}

/** Whether at least a quarter of an element is on screen. */
export function useInView<T extends HTMLElement>() {
  const ref = useRef<T>(null);
  const [seen, setSeen] = useState(false);
  useEffect(() => {
    if (!ref.current) return;
    const io = new IntersectionObserver(([e]) => setSeen(e.isIntersecting), { threshold: 0.25 });
    io.observe(ref.current);
    return () => io.disconnect();
  }, []);
  return [ref, seen] as const;
}

export const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
