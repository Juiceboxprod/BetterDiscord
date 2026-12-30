export interface Fit { size: number; lines: string[] }
/** measure(text, size) returns width in px. */
export type Measure = (text: string, size: number) => number;

export const LINE = 1.02;

/**
 * Largest size at which the text fits the box. The result never overflows:
 * if it has to go below the legible minimum the caller raises a warning.
 */
export function fitText(measure: Measure, text: string, w: number, h: number, maxSize: number, maxLines: number): Fit {
  const words = text.split(/\s+/).filter(Boolean);
  if (!words.length) return { size: maxSize, lines: [] };
  const sizeFor = (lines: string[]) => {
    const widest = Math.max(...lines.map(l => measure(l, 100)));
    const byWidth = widest > 0 ? (w / widest) * 100 : maxSize;
    return Math.min(maxSize, byWidth, h / (LINE * lines.length));
  };
  let best: Fit = { size: sizeFor([words.join(' ')]), lines: [words.join(' ')] };
  for (let n = 2; n <= Math.min(maxLines, words.length); n++) {
    for (const lines of splits(words, n)) {
      const size = sizeFor(lines);
      // Only wrap when it buys a clearly bigger result.
      if (size > best.size * (lines.length > best.lines.length ? 1.18 : 1)) best = { size, lines };
    }
  }
  return best;
}

function splits(words: string[], n: number): string[][] {
  if (n === 1) return [[words.join(' ')]];
  const out: string[][] = [];
  for (let i = 1; i <= words.length - n + 1; i++)
    for (const rest of splits(words.slice(i), n - 1)) out.push([words.slice(0, i).join(' '), ...rest]);
  return out.slice(0, 200);
}
