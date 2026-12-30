import type { ThemeId } from '../model';
import type { Role } from './scene';

export const MOTION = { duration: 7, fps: 30 };

export interface Pose { alpha: number; dx: number; dy: number; scale: number }
const clamp = (v: number) => Math.min(1, Math.max(0, v));
const out = (v: number) => 1 - (1 - v) ** 4;
const back = (v: number) => 1 + 2.2 * (v - 1) ** 3 + 1.2 * (v - 1) ** 2;

const CUE: Record<Role, [start: number, length: number]> = {
  bg: [0, 0.5], decor: [0, 0.6], logo: [0.15, 0.7], photoA: [0.3, 1.1], photoB: [0.5, 1.1],
  headline: [1.0, 0.6], nameA: [1.35, 0.6], vs: [1.85, 0.45], nameB: [2.2, 0.6], meta: [2.7, 0.7],
};

/** Pose of a layer at time t (seconds). dx/dy are fractions of the canvas. */
export function pose(role: Role, t: number, theme: ThemeId): Pose {
  const [start, len] = CUE[role];
  const slow = theme === 'championship' ? 1.45 : theme === 'underground' ? 0.6 : 1;
  let k = clamp((t - start) / (len * slow));
  if (theme === 'underground') k = Math.floor(k * 5) / 5; // stop-motion steps
  const e = out(k);
  const calm = theme === 'championship';
  const p: Pose = { alpha: e, dx: 0, dy: 0, scale: 1 };
  const drift = clamp(t / MOTION.duration);
  if (role === 'photoA' || role === 'photoB') {
    const dir = role === 'photoA' ? -1 : 1;
    p.dx = calm ? 0 : dir * 0.09 * (1 - e);
    p.scale = 1 + 0.045 * drift;
  } else if (role === 'nameA' || role === 'nameB') {
    if (calm) p.dy = 0.012 * (1 - e);
    else p.dx = (role === 'nameA' ? -0.12 : 0.12) * (1 - e);
  } else if (role === 'vs') {
    p.scale = calm ? 1 : 1 + 0.9 * (1 - back(k));
  } else if (role === 'headline') {
    p.scale = 1 + 0.12 * (1 - e);
  } else if (role === 'meta' || role === 'logo') {
    p.dy = 0.01 * (1 - e);
  }
  return p;
}
