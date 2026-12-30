import type { Brand, ThemeId } from '../model';
import { alpha, mix } from './color';
import type { Box } from './geometry';
import type { FontSpec, ShapeLayer } from './scene';

export type Slot = Box & { side: 'photoA' | 'photoB' };

export interface Theme {
  id: ThemeId;
  name: string;
  blurb: string;
  display: FontSpec; // names and big words
  accentFont: FontSpec; // VS and kickers
  meta: FontSpec;
  nameTracking: number;
  metaTracking: number;
  treatment: 'none' | 'punch' | 'mono';
  background(ctx: CanvasRenderingContext2D, W: number, H: number, brand: Brand, slots: Slot[]): void;
  foreground?(ctx: CanvasRenderingContext2D, W: number, H: number, brand: Brand): void;
  plates: boolean;
  metal: boolean;
  outlineWords: boolean;
}

/** Deterministic noise so preview and export are identical. */
export function rng(seed: number) {
  let s = seed >>> 0 || 1;
  return () => ((s = (Math.imul(s ^ (s >>> 15), 2246822507) + 0x6d2b79f5) >>> 0) / 4294967296);
}
const fill = (ctx: CanvasRenderingContext2D, style: string | CanvasGradient, x: number, y: number, w: number, h: number) => {
  ctx.fillStyle = style;
  ctx.fillRect(x, y, w, h);
};
function poly(ctx: CanvasRenderingContext2D, pts: [number, number][], style: string | CanvasGradient) {
  ctx.fillStyle = style;
  ctx.beginPath();
  pts.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
  ctx.closePath();
  ctx.fill();
}
function radial(ctx: CanvasRenderingContext2D, x: number, y: number, r: number, color: string, a: number) {
  const g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, alpha(color, a));
  g.addColorStop(1, alpha(color, 0));
  return g;
}

let grainTile: HTMLCanvasElement | undefined;
function grain(ctx: CanvasRenderingContext2D, W: number, H: number, opacity: number) {
  if (!grainTile) {
    grainTile = document.createElement('canvas');
    grainTile.width = grainTile.height = 256;
    const g = grainTile.getContext('2d')!;
    const img = g.createImageData(256, 256);
    const r = rng(77);
    for (let i = 0; i < img.data.length; i += 4) {
      const v = r() > 0.5 ? 255 : 0;
      img.data[i] = img.data[i + 1] = img.data[i + 2] = v;
      img.data[i + 3] = r() * 255;
    }
    g.putImageData(img, 0, 0);
  }
  ctx.save();
  ctx.globalAlpha *= opacity;
  ctx.fillStyle = ctx.createPattern(grainTile, 'repeat')!;
  ctx.fillRect(0, 0, W, H);
  ctx.restore();
}

/** Irregular torn-paper edge along the top of a band. */
export function torn(ctx: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, color: string, seed: number, jag = 9) {
  const r = rng(seed);
  const pts: [number, number][] = [];
  for (let px = x; px < x + w; px += 18 + r() * 22) pts.push([px, y + (r() - 0.5) * jag * 2]);
  pts.push([x + w, y]);
  for (let px = x + w; px > x; px -= 18 + r() * 22) pts.push([px, y + h + (r() - 0.5) * jag * 2]);
  pts.push([x, y + h]);
  poly(ctx, pts, color);
}

const mainEventTheme: Theme = {
  id: 'main-event', name: 'Main Event', blurb: 'Broadcast contrast, split colour, hard type',
  display: { family: 'Anton', weight: 400 },
  accentFont: { family: 'Barlow Condensed', weight: 800, style: 'italic' },
  meta: { family: 'Barlow Condensed', weight: 600 },
  nameTracking: 0.005, metaTracking: 0.16, treatment: 'punch', plates: false, metal: false, outlineWords: true,
  background(ctx, W, H, b, slots) {
    fill(ctx, b.background, 0, 0, W, H);
    // Two corner colours divided by a single hard diagonal.
    const lean = W * 0.09, floor = H * 0.86;
    const side = (pts: [number, number][], c: string) => {
      const g = ctx.createLinearGradient(0, 0, 0, floor);
      g.addColorStop(0, mix(b.background, c, 0.92));
      g.addColorStop(0.55, mix(b.background, c, 0.5));
      g.addColorStop(1, b.background);
      poly(ctx, pts, g);
    };
    side([[0, 0], [W / 2 + lean, 0], [W / 2 - lean, floor], [0, floor]], b.primary);
    side([[W / 2 + lean, 0], [W, 0], [W, floor], [W / 2 - lean, floor]], b.secondary);
    poly(ctx, [[W / 2 + lean - 3, 0], [W / 2 + lean + 3, 0], [W / 2 - lean + 3, floor], [W / 2 - lean - 3, floor]], alpha(b.text, 0.55));
    for (const s of slots) fill(ctx, radial(ctx, s.x + s.w / 2, s.y + s.h * 0.3, Math.max(s.w, s.h) * 0.55, '#ffffff', 0.13), 0, 0, W, H);
    fill(ctx, radial(ctx, W / 2, H * 1.05, Math.max(W, H) * 0.75, '#000000', 0.85), 0, 0, W, H);
    grain(ctx, W, H, 0.035);
  },
  foreground(ctx, W, H, b) {
    const t = Math.round(Math.min(W, H) * 0.009);
    fill(ctx, b.primary, 0, H - t, W / 2, t);
    fill(ctx, b.secondary, W / 2, H - t, W / 2, t);
  },
};

const undergroundTheme: Theme = {
  id: 'underground', name: 'Underground', blurb: 'Photocopy grit, torn tape, loud type',
  display: { family: 'Oswald', weight: 700 },
  accentFont: { family: 'Anton', weight: 400 },
  meta: { family: 'Space Mono', weight: 700 },
  nameTracking: -0.005, metaTracking: 0.04, treatment: 'mono', plates: true, metal: false, outlineWords: false,
  background(ctx, W, H, b, slots) {
    fill(ctx, mix(b.background, '#3a3834', 0.35), 0, 0, W, H);
    const r = rng(1234);
    // Flat poster blocks behind the portraits.
    slots.forEach(s => {
      const c = s.side === 'photoB' ? mix(b.secondary, '#000000', 0.12) : mix(b.primary, '#000000', 0.08);
      const x = s.x + s.w * 0.1, y = s.y + s.h * 0.08, w = s.w * 0.8, h = s.h * 0.72;
      poly(ctx, [[x + r() * 30, y + r() * 30], [x + w - r() * 20, y - r() * 24], [x + w + r() * 20, y + h], [x - r() * 24, y + h - r() * 40]], c);
    });
    // Halftone fade.
    ctx.fillStyle = alpha('#000000', 0.34);
    const step = Math.max(14, Math.round(W / 74));
    for (let y = 0; y < H; y += step)
      for (let x = (y / step) % 2 ? step / 2 : 0; x < W; x += step) {
        const rad = (step * 0.36 * y) / H;
        if (rad > 0.7) { ctx.beginPath(); ctx.arc(x, y, rad, 0, Math.PI * 2); ctx.fill(); }
      }
    const g = ctx.createLinearGradient(0, H * 0.45, 0, H);
    g.addColorStop(0, alpha(b.background, 0));
    g.addColorStop(1, alpha(b.background, 0.94));
    fill(ctx, g, 0, 0, W, H);
    grain(ctx, W, H, 0.09);
  },
  foreground(ctx, W, H, b) {
    grain(ctx, W, H, 0.055);
    const r = rng(9);
    ctx.save();
    ctx.globalAlpha *= 0.5;
    for (let i = 0; i < 70; i++) fill(ctx, b.text, r() * W, r() * H, 1 + r() * 3, 1 + r() * 2);
    ctx.restore();
    torn(ctx, -20, H - H * 0.012, W + 40, H * 0.04, b.primary, 41, 6);
  },
};

const championshipTheme: Theme = {
  id: 'championship', name: 'Championship', blurb: 'Quiet, engraved, gold-line prestige',
  display: { family: 'Cinzel', weight: 700 },
  accentFont: { family: 'Cormorant Garamond', weight: 600, style: 'italic' },
  meta: { family: 'Inter', weight: 500 },
  nameTracking: 0.02, metaTracking: 0.26, treatment: 'none', plates: false, metal: true, outlineWords: false,
  background(ctx, W, H, b, slots) {
    fill(ctx, mix(b.background, '#000000', 0.2), 0, 0, W, H);
    for (const s of slots) {
      fill(ctx, radial(ctx, s.x + s.w / 2, s.y + s.h * 0.28, Math.max(s.w, s.h) * 0.62, mix(b.accent, '#8a8a8a', 0.5), 0.2), 0, 0, W, H);
    }
    fill(ctx, radial(ctx, W / 2, -H * 0.1, H * 0.7, '#ffffff', 0.07), 0, 0, W, H);
    grain(ctx, W, H, 0.028);
  },
  foreground(ctx, W, H, b) {
    const m = Math.round(Math.min(W, H) * 0.024);
    const g = ctx.createLinearGradient(0, 0, W, H);
    g.addColorStop(0, mix(b.accent, '#ffffff', 0.35));
    g.addColorStop(0.5, mix(b.accent, '#000000', 0.45));
    g.addColorStop(1, b.accent);
    ctx.strokeStyle = g;
    ctx.lineWidth = 2;
    ctx.strokeRect(m, m, W - m * 2, H - m * 2);
    ctx.lineWidth = 1;
    ctx.globalAlpha *= 0.5;
    ctx.strokeRect(m + 9, m + 9, W - (m + 9) * 2, H - (m + 9) * 2);
    ctx.globalAlpha *= 2;
  },
};

/** Add a theme here and it appears everywhere: editor, batch export, motion. */
export const THEMES: Record<ThemeId, Theme> = {
  'main-event': mainEventTheme,
  underground: undergroundTheme,
  championship: championshipTheme,
};
export type { ShapeLayer };
