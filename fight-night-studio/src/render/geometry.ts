import type { AssetMeta, LayerOverride } from '../model';

export interface Box { x: number; y: number; w: number; h: number }
export const box = (x: number, y: number, w: number, h: number): Box => ({ x, y, w, h });

export function transformBox(b: Box, o: LayerOverride | undefined, W: number, H: number): Box {
  if (!o) return b;
  const s = o.scale ?? 1;
  return {
    x: b.x + (b.w * (1 - s)) / 2 + (o.dx ?? 0) * W,
    y: b.y + (b.h * (1 - s)) / 2 + (o.dy ?? 0) * H,
    w: b.w * s,
    h: b.h * s,
  };
}

export interface Placement { x: number; y: number; w: number; h: number; scale: number }

/**
 * Where to draw a portrait inside its slot. Always a uniform scale (no
 * stretching). Cutouts are fitted by subject bounds, photos cover the slot and
 * are positioned around the face point.
 */
export function placePortrait(a: AssetMeta, slot: Box, o: LayerOverride = {}): Placement {
  const zoom = o.zoom ?? 1;
  const panX = (o.panX ?? 0) * slot.w;
  const panY = (o.panY ?? 0) * slot.h;
  const fx = o.flip ? 1 - a.focal.x : a.focal.x;
  const bx = o.flip ? 1 - a.bbox.x - a.bbox.w : a.bbox.x;
  if (a.hasAlpha) {
    const sw = a.bbox.w * a.width, sh = a.bbox.h * a.height;
    const scale = Math.min((slot.h * 0.97) / sh, (slot.w * (slot.h / slot.w > 1.45 ? 1.6 : 1.3)) / sw) * zoom;
    const w = a.width * scale, h = a.height * scale;
    // Subject centred, standing on the slot floor; headroom stays inside.
    let x = slot.x + slot.w / 2 - (bx + a.bbox.w / 2) * w;
    let y = slot.y + slot.h - (a.bbox.y + a.bbox.h) * h;
    // When zoomed, grow around the face rather than pushing the head out.
    const headTop = y + a.bbox.y * h;
    if (headTop < slot.y + slot.h * 0.03) y += slot.y + slot.h * 0.03 - headTop;
    return { x: x + panX, y: y + panY, w, h, scale };
  }
  const scale = Math.max(slot.w / a.width, slot.h / a.height) * zoom;
  const w = a.width * scale, h = a.height * scale;
  const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
  const x = clamp(slot.x + slot.w * 0.5 - fx * w + panX, slot.x + slot.w - w, slot.x);
  const y = clamp(slot.y + slot.h * 0.3 - a.focal.y * h + panY, slot.y + slot.h - h, slot.y);
  return { x, y, w, h, scale };
}

export function facePoint(a: AssetMeta, p: Placement, flip?: boolean) {
  return { x: p.x + (flip ? 1 - a.focal.x : a.focal.x) * p.w, y: p.y + a.focal.y * p.h };
}
export const inside = (pt: { x: number; y: number }, b: Box) =>
  pt.x >= b.x && pt.x <= b.x + b.w && pt.y >= b.y && pt.y <= b.y + b.h;
