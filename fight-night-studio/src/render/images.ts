import type { AssetMeta } from '../model';
import type { Theme } from './themes';

export interface Loaded { meta: AssetMeta; bitmap: ImageBitmap }
export type AssetMap = Map<string, Loaded>;

const cache = new WeakMap<ImageBitmap, Map<string, CanvasImageSource>>();

/**
 * Theme grade applied to a copy; the uploaded original is never touched.
 * Done per pixel because Safari has no ctx.filter.
 */
export function treated(bitmap: ImageBitmap, t: Theme['treatment']): CanvasImageSource {
  if (t === 'none') return bitmap;
  let m = cache.get(bitmap);
  if (!m) cache.set(bitmap, (m = new Map()));
  const hit = m.get(t);
  if (hit) return hit;
  const k = Math.min(1, 2400 / Math.max(bitmap.width, bitmap.height));
  const c = document.createElement('canvas');
  c.width = Math.max(1, Math.round(bitmap.width * k));
  c.height = Math.max(1, Math.round(bitmap.height * k));
  const g = c.getContext('2d', { willReadFrequently: true })!;
  g.drawImage(bitmap, 0, 0, c.width, c.height);
  const img = g.getImageData(0, 0, c.width, c.height);
  const d = img.data;
  const lut = new Uint8ClampedArray(256);
  const gain = t === 'mono' ? 1.38 : 1.12;
  for (let i = 0; i < 256; i++) lut[i] = (i - 122) * gain + (t === 'mono' ? 126 : 121);
  for (let i = 0; i < d.length; i += 4) {
    if (t === 'mono') {
      const l = lut[(d[i] * 54 + d[i + 1] * 183 + d[i + 2] * 19) >> 8];
      d[i] = d[i + 1] = d[i + 2] = l;
    } else {
      d[i] = lut[d[i]];
      d[i + 1] = lut[d[i + 1]];
      d[i + 2] = lut[d[i + 2]];
    }
  }
  g.putImageData(img, 0, 0);
  m.set(t, c);
  return c;
}
