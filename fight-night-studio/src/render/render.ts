import { FORMATS, type AssetMeta, type FormatId, type Graphic, type Project } from '../model';
import { alpha, contrast, mix } from './color';
import { facePoint, inside, placePortrait, transformBox, type Box } from './geometry';
import { treated, type AssetMap } from './images';
import { layout } from './layouts';
import { pose } from './motion';
import type { Hit, Layer, PhotoLayer, TextLayer, Warning } from './scene';
import { fitText, LINE } from './text';
import { rng, THEMES, torn, type Theme } from './themes';

export interface RenderOptions {
  transparent?: boolean;
  /** Seconds into the animated announcement; omit for the still. */
  time?: number;
}
export interface RenderResult { hits: Hit[]; warnings: Warning[]; theme: Theme }

export function graphicTheme(p: Project, g: Graphic) {
  return THEMES[p.overrides[g.key]?.theme ?? p.theme] ?? THEMES['main-event'];
}

const quote = (f: string) => `"${f.replace(/"/g, '')}"`;
const cssFont = (l: TextLayer, size: number, headline?: string) =>
  `${l.font.style ?? 'normal'} ${l.font.weight} ${size}px ${headline ? quote(headline) + ', ' : ''}${quote(l.font.family)}, "Arial Narrow", sans-serif`;

export function renderGraphic(
  canvas: HTMLCanvasElement, p: Project, g: Graphic, format: FormatId, assets: AssetMap, opts: RenderOptions = {},
): RenderResult {
  const { w: W, h: H } = FORMATS[format];
  if (canvas.width !== W || canvas.height !== H) { canvas.width = W; canvas.height = H; }
  const ctx = canvas.getContext('2d')!;
  ctx.setTransform(1, 0, 0, 1, 0, 0);
  ctx.globalAlpha = 1;
  ctx.clearRect(0, 0, W, H);
  ctx.imageSmoothingQuality = 'high';

  const theme = graphicTheme(p, g);
  const go = p.overrides[g.key] ?? {};
  const lo = go.formats?.[format] ?? {};
  const layers = layout({ p, g, theme, W, H });
  const warnings: Warning[] = [];
  const hits: Hit[] = [];
  const faces: { pt: { x: number; y: number }; name: string; order: number }[] = [];
  const margin = Math.round(Math.min(W, H) * p.safeMargin) - 2;

  const moving = opts.time !== undefined;
  const posed = (role: Layer['role'], b: Box | null, draw: () => void) => {
    if (!moving) return draw();
    const m = pose(role, opts.time!, theme.id);
    const cx = b ? b.x + b.w / 2 : W / 2, cy = b ? b.y + b.h / 2 : H / 2;
    ctx.save();
    ctx.globalAlpha = m.alpha;
    ctx.translate(cx + m.dx * W, cy + m.dy * H);
    ctx.scale(m.scale, m.scale);
    ctx.translate(-cx, -cy);
    draw();
    ctx.restore();
  };

  if (!opts.transparent) {
    if (moving) { ctx.fillStyle = '#000'; ctx.fillRect(0, 0, W, H); }
    const slots = layers.filter((l): l is PhotoLayer => l.kind === 'photo').map(l => ({ ...l.box, side: l.role as 'photoA' | 'photoB' }));
    posed('bg', null, () => theme.background(ctx, W, H, p.brand, slots));
  }

  layers.forEach((layer, order) => {
    const o = lo[layer.id];
    if (o?.hidden) return;
    if (layer.kind === 'shape') {
      if (opts.transparent && layer.background) return;
      ctx.save();
      posed(layer.role, null, () => layer.draw(ctx));
      ctx.restore();
      return;
    }
    const b = transformBox(layer.box, o, W, H);
    ctx.save();
    if (layer.kind === 'photo') {
      const loaded = layer.assetId ? assets.get(layer.assetId) : undefined;
      posed(layer.role, b, () => {
        if (!loaded) return drawPlaceholder(ctx, b);
        const face = drawPhoto(ctx, b, layer, loaded.meta, treated(loaded.bitmap, theme.treatment), o);
        faces.push({ pt: face.pt, name: layer.label, order });
        if (face.upscale > 1.2)
          warnings.push({ level: 'warn', layerId: layer.id, message: `${layer.label}: low resolution, enlarged ${Math.round(face.upscale * 100)}% (${loaded.meta.width}×${loaded.meta.height}).` });
        if (!inside(face.pt, { x: 0, y: 0, w: W, h: H }) || !inside(face.pt, b))
          warnings.push({ level: 'warn', layerId: layer.id, message: `${layer.label}: face point is cropped out. Adjust pan or zoom.` });
      });
      if (!loaded) warnings.push({ level: 'warn', layerId: layer.id, message: `${layer.label}: no portrait, showing a placeholder.` });
      hits.push({ id: layer.id, label: layer.label, kind: 'photo', role: layer.role, box: b });
    } else if (layer.kind === 'logo') {
      const loaded = p.brand.logoAssetId ? assets.get(p.brand.logoAssetId) : undefined;
      posed('logo', b, () => drawLogo(ctx, b, o?.align ?? layer.align, loaded, p, theme));
      if (!loaded) warnings.push({ level: 'info', layerId: 'logo', message: 'No promotion logo uploaded; using the promotion name.' });
      hits.push({ id: 'logo', label: layer.label, kind: 'logo', role: 'logo', box: b });
    } else {
      const text = (go.text?.[layer.id] ?? layer.text).trim();
      if (!text) { ctx.restore(); return; }
      const l: TextLayer = {
        ...layer, box: b,
        text: go.text?.[layer.id] !== undefined ? text.toUpperCase() : text,
        color: go.color?.[layer.id] ?? layer.color,
        metal: go.color?.[layer.id] ? false : layer.metal,
        align: o?.align ?? layer.align,
        maxSize: layer.maxSize * (o?.scale ?? 1),
      };
      let drawn = { size: 0, box: b };
      posed(l.role, b, () => (drawn = drawText(ctx, l, p)));
      if (drawn.size < l.minSize - 0.5)
        warnings.push({ level: 'warn', layerId: l.id, message: `${l.label}: text is very small (${Math.round(drawn.size)}px). Shorten it or scale the layer up.` });
      const d = drawn.box;
      if (d.x < margin || d.y < margin || d.x + d.w > W - margin || d.y + d.h > H - margin)
        warnings.push({ level: 'warn', layerId: l.id, message: `${l.label}: outside the safe margin.` });
      for (const f of faces)
        if (f.order < order && inside(f.pt, d))
          warnings.push({ level: 'warn', layerId: l.id, message: `${l.label} covers ${f.name}'s face.` });
      hits.push({ id: l.id, label: l.label, kind: 'text', role: l.role, box: b });
    }
    ctx.restore();
  });

  if (!opts.transparent && theme.foreground) {
    ctx.save();
    posed('decor', null, () => theme.foreground!(ctx, W, H, p.brand));
    ctx.restore();
  }
  if (contrast(p.brand.text, p.brand.background) < 3)
    warnings.push({ level: 'warn', message: 'Promotion text colour has low contrast against the background colour.' });
  return { hits, warnings, theme };
}

let scratch: HTMLCanvasElement | undefined;
function drawPhoto(
  ctx: CanvasRenderingContext2D, b: Box, l: PhotoLayer, meta: AssetMeta, src: CanvasImageSource,
  o: Parameters<typeof placePortrait>[2],
) {
  const pl = placePortrait(meta, b, o);
  // Cutouts may spill past their slot a little; photos are framed by it.
  const spill = meta.hasAlpha ? b.w * 0.45 : 0;
  const ax = Math.floor(b.x - spill), ay = Math.floor(b.y), aw = Math.ceil(b.w + spill * 2), ah = Math.ceil(b.h);
  scratch ??= document.createElement('canvas');
  scratch.width = Math.max(1, aw);
  scratch.height = Math.max(1, ah);
  const s = scratch.getContext('2d')!;
  s.imageSmoothingQuality = 'high';
  s.save();
  s.translate(pl.x - ax, pl.y - ay);
  if (o?.flip) { s.translate(pl.w, 0); s.scale(-1, 1); }
  s.drawImage(src, 0, 0, pl.w, pl.h);
  s.restore();
  s.globalCompositeOperation = 'destination-in';
  const fade = (x0: number, y0: number, x1: number, y1: number) => {
    const g = s.createLinearGradient(x0, y0, x1, y1);
    g.addColorStop(0, 'rgba(0,0,0,0)');
    g.addColorStop(0.35, 'rgba(0,0,0,.55)');
    g.addColorStop(1, '#000');
    s.fillStyle = g;
    s.fillRect(0, 0, aw, ah);
  };
  if (l.fadeBottom) fade(0, ah, 0, ah * (1 - l.fadeBottom));
  // Opaque photos need soft side edges so they sit in the composition.
  // Cutouts carry their own edges, and fading them would erase the spill area.
  if (!meta.hasAlpha) {
    // A photo with its own background must never end in a hard line mid-canvas.
    const W = ctx.canvas.width;
    const left = b.x > 1 ? Math.max(l.fadeLeft ?? 0, 0.2) : l.fadeLeft ?? 0;
    const right = b.x + b.w < W - 1 ? Math.max(l.fadeRight ?? 0, 0.2) : l.fadeRight ?? 0;
    if (left) fade(spill, 0, spill + b.w * left, 0);
    if (right) fade(aw - spill, 0, aw - spill - b.w * right, 0);
    if (b.y > 1) fade(0, 0, 0, ah * 0.22);
  }
  ctx.save();
  ctx.globalAlpha *= l.opacity ?? 1;
  ctx.drawImage(scratch, ax, ay);
  ctx.restore();
  return { pt: facePoint(meta, pl, o?.flip), upscale: pl.scale };
}

/** Neutral geometric figure. Deliberately nobody's likeness. */
function drawPlaceholder(ctx: CanvasRenderingContext2D, b: Box) {
  const cx = b.x + b.w / 2;
  const r = Math.min(b.w * 0.19, b.h * 0.13);
  const hy = b.y + b.h * 0.24;
  const g = ctx.createLinearGradient(0, b.y, 0, b.y + b.h);
  g.addColorStop(0, 'rgba(255,255,255,.22)');
  g.addColorStop(1, 'rgba(255,255,255,0)');
  ctx.fillStyle = g;
  ctx.beginPath();
  ctx.arc(cx, hy, r, 0, Math.PI * 2);
  ctx.fill();
  ctx.beginPath();
  ctx.moveTo(cx - r * 2.3, b.y + b.h);
  ctx.quadraticCurveTo(cx - r * 2.3, hy + r * 1.35, cx, hy + r * 1.35);
  ctx.quadraticCurveTo(cx + r * 2.3, hy + r * 1.35, cx + r * 2.3, b.y + b.h);
  ctx.fill();
}

function drawLogo(
  ctx: CanvasRenderingContext2D, b: Box, align: string, loaded: ReturnType<AssetMap['get']>, p: Project, theme: Theme,
) {
  if (loaded) {
    const { meta, bitmap } = loaded;
    const bb = meta.hasAlpha ? meta.bbox : { x: 0, y: 0, w: 1, h: 1 };
    const sw = bb.w * meta.width, sh = bb.h * meta.height;
    const k = Math.min(b.w / sw, b.h / sh, (b.h * 3.2) / sw); // contain: never distorted
    const w = sw * k, h = sh * k;
    const x = align === 'left' ? b.x : align === 'right' ? b.x + b.w - w : b.x + (b.w - w) / 2;
    ctx.drawImage(bitmap, bb.x * meta.width, bb.y * meta.height, sw, sh, x, b.y + (b.h - h) / 2, w, h);
    return;
  }
  if (!p.brand.name) return;
  drawText(ctx, {
    kind: 'text', id: 'logo-text', label: 'Promotion', role: 'logo', box: { ...b, y: b.y + b.h * 0.22, h: b.h * 0.56 },
    text: p.brand.name.toUpperCase(), font: theme.meta, maxSize: b.h * 0.4, minSize: 0, color: p.brand.text,
    align: align as 'center', tracking: 0.24, shadow: true, maxLines: 2,
  }, p);
}

function metalFill(ctx: CanvasRenderingContext2D, accent: string, y: number, h: number) {
  const g = ctx.createLinearGradient(0, y, 0, y + h);
  g.addColorStop(0, mix(accent, '#ffffff', 0.72));
  g.addColorStop(0.42, mix(accent, '#ffffff', 0.18));
  g.addColorStop(0.58, mix(accent, '#000000', 0.3));
  g.addColorStop(1, mix(accent, '#ffffff', 0.35));
  return g;
}

function drawText(ctx: CanvasRenderingContext2D, l: TextLayer, p: Project): { size: number; box: Box } {
  const b = l.box;
  // A user-installed headline font replaces theme display faces on big type only.
  const headline = Object.values(THEMES).some(t => t.display === l.font) ? p.fonts.headline : undefined;
  const track = l.tracking ?? 0;
  const measure = (s: string, size: number) => {
    ctx.font = cssFont(l, size, headline);
    return ctx.measureText(s).width + track * size * Math.max(0, s.length - 1);
  };
  const pad = l.plate ? 0.84 : 1;
  const italic = l.font.style === 'italic' ? 0.94 : 1;
  const fit = fitText(measure, l.text, b.w * pad * italic, b.h * pad, l.maxSize, l.maxLines ?? 1);
  if (!fit.lines.length) return { size: fit.size, box: b };
  const size = fit.size;
  ctx.font = cssFont(l, size, headline);
  ctx.textBaseline = 'alphabetic';
  ctx.textAlign = 'left';
  const cap = ctx.measureText('H').actualBoundingBoxAscent || size * 0.7;
  const lineH = Math.min(size * LINE * 1.04, fit.lines.length > 1 ? (b.h - cap) / (fit.lines.length - 1) : size);
  const blockH = cap + lineH * (fit.lines.length - 1);
  const top = b.y + (b.h - blockH) / 2;
  const widths = fit.lines.map(s => measure(s, size));
  const widest = Math.max(...widths);
  const xFor = (w: number) => (l.align === 'left' ? b.x : l.align === 'right' ? b.x + b.w - w : b.x + (b.w - w) / 2);
  const bounds = { x: xFor(widest), y: top, w: widest, h: blockH };

  ctx.save();
  if (l.plate) {
    const px = size * 0.2, py = size * 0.14;
    const cx = bounds.x + widest / 2, cy = top + blockH / 2;
    ctx.translate(cx, cy);
    ctx.rotate(l.plate.tilt ?? 0);
    ctx.translate(-cx, -cy);
    ctx.shadowColor = 'rgba(0,0,0,.35)';
    ctx.shadowOffsetY = size * 0.07;
    if (l.plate.rough) torn(ctx, bounds.x - px, top - py, widest + px * 2, blockH + py * 2, l.plate.color, Math.round(rng(l.text.length + 3)() * 1e6), Math.max(2, size * 0.035));
    else { ctx.fillStyle = l.plate.color; ctx.fillRect(bounds.x - px * 1.6, top - py, widest + px * 3.2, blockH + py * 2); }
    ctx.shadowColor = 'transparent';
    ctx.shadowOffsetY = 0;
  } else if (l.shadow) {
    ctx.shadowColor = alpha('#000000', 0.6);
    ctx.shadowBlur = Math.max(4, size * 0.14);
    ctx.shadowOffsetY = size * 0.035;
  }
  ctx.font = cssFont(l, size, headline);
  fit.lines.forEach((line, i) => {
    const y = top + cap + i * lineH;
    let x = xFor(widths[i]);
    ctx.fillStyle = l.metal ? metalFill(ctx, p.brand.accent, y - cap, cap) : l.color;
    if (!track) ctx.fillText(line, x, y);
    else for (const ch of line) { ctx.fillText(ch, x, y); x += ctx.measureText(ch).width + track * size; }
  });
  ctx.restore();
  return { size, box: bounds };
}
