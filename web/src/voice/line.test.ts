import { describe, expect, test } from 'vitest';
import { brush, lineFor, stroke, thin } from './line';

describe('the voice line', () => {
  test('a command finds its measured line, whatever the punctuation', () => {
    expect(lineFor('Study mode!')?.text).toBe('Pilot, study mode.');
    expect(lineFor('make me a sandwich')).toBeUndefined();
  });
  test('louder is thicker, silence keeps a thread, and the ends taper', () => {
    const [start, quiet, loud, end] = brush([0.2, 1]);
    expect([start, end]).toEqual([0, 0]);
    expect(loud).toBeGreaterThan(quiet);
    expect(stroke([0.5], 100, 40)).toBe(''); // one sample is no line
    const n = (stroke([0, 1, 0], 100, 40, 4).match(/-?[\d.]+/g) ?? []).map(Number);
    const ys = n.filter((_, i) => i % 2); // x, y, x, y, …
    expect(Math.min(...ys)).toBeGreaterThanOrEqual(0);
    expect(Math.max(...ys)).toBeLessThanOrEqual(40);
  });
  test('thinning keeps the loudest of each group', () => {
    expect(thin([0, 1, 0, 0, 0.5, 0], 2)).toEqual([1, 0.5]);
    expect(thin([0.1, 0.2], 5)).toEqual([0.1, 0.2]);
  });
});
