import { formatDate, mainEvent, matchTitle, sideName, type Graphic, type Match, type Project, type Side } from '../model';
import { alpha, inkOn } from './color';
import { box, type Box } from './geometry';
import type { Layer, Role, TextLayer } from './scene';
import type { Theme } from './themes';

export interface LayoutCtx { p: Project; g: Graphic; theme: Theme; W: number; H: number }

interface Frame { W: number; H: number; m: number; x: number; y: number; w: number; b: number; wide: boolean; story: boolean; u: number }
function frame({ p, W, H }: LayoutCtx): Frame {
  const m = Math.round(Math.min(W, H) * p.safeMargin);
  const story = H / W > 1.6;
  // Stories lose space to platform UI at the top and bottom.
  const top = story ? Math.max(m, H * 0.085) : m;
  const bottom = story ? H - Math.max(m, H * 0.11) : H - m;
  return { W, H, m, x: m, y: top, w: W - m * 2, b: bottom, wide: W > H * 1.2, story, u: Math.min(W, H) / 1080 };
}

type TextOpts = Partial<TextLayer> & { size?: number };
function textMaker(c: LayoutCtx, f: Frame) {
  const { theme, p } = c;
  return {
    name(id: string, label: string, role: Role, b: Box, text: string, o: TextOpts = {}): TextLayer {
      return {
        kind: 'text', id, label, role, box: b, text: text.toUpperCase(), font: theme.display,
        maxSize: b.h, minSize: 40 * f.u, color: p.brand.text, align: 'center', maxLines: 2,
        tracking: theme.nameTracking, shadow: !theme.plates, ...o,
      };
    },
    meta(id: string, label: string, b: Box, text: string, o: TextOpts = {}): TextLayer {
      // Stories are read small and full screen, so supporting type steps up.
      const k = f.story ? 1.2 : 1;
      return {
        kind: 'text', id, label, role: 'meta', text: text.toUpperCase(), font: theme.meta,
        box: box(b.x, b.y - (b.h * (k - 1)) / 2, b.w, b.h * k),
        maxSize: (o.size ?? 30) * f.u * k, minSize: 17 * f.u, color: p.brand.text, align: 'center', maxLines: 1,
        tracking: id === 'footer' ? theme.metaTracking * 0.55 : theme.metaTracking, shadow: true, ...o,
      };
    },
  };
}

const join = (...a: string[]) => a.filter(s => s && s.trim()).join('  •  ');
const whenWhere = (p: Project) => join(formatDate(p.event.date), p.event.time, p.event.venue, p.event.city);
const kickerText = (m: Match) => m.championship || (m.type === 'tag' ? 'Tag Team Match' : 'Singles Match');
const typeText = (m: Match) =>
  join(m.championship ? (m.type === 'tag' ? 'Tag Team Championship Match' : 'Championship Match') : '', m.stipulation);

/** Portrait layers for one side inside a slot; tag sides overlap two cutouts. */
function sidePhotos(side: Side, i: 0 | 1, slot: Box, extra: Partial<Extract<Layer, { kind: 'photo' }>> = {}): Layer[] {
  const role: Role = i ? 'photoB' : 'photoA';
  const n = side.wrestlers.length;
  const layer = (w: number, b: Box, more = {}): Layer => ({
    kind: 'photo', id: `photo-${i}-${w}`, label: side.wrestlers[w]?.name || `Portrait ${i ? 'B' : 'A'}`,
    role, box: b, assetId: side.wrestlers[w]?.assetId, fadeBottom: 0.3, ...extra, ...more,
  });
  if (n < 2) return [layer(0, slot)];
  const w = slot.w * 0.58;
  const outer = i ? slot.x + slot.w - w : slot.x;
  const innerX = i ? slot.x : slot.x + slot.w - w;
  return [
    layer(1, box(innerX, slot.y + slot.h * 0.02, w, slot.h * 0.98)),
    layer(0, box(outer, slot.y, w, slot.h)),
  ];
}

function logo(b: Box, align: 'left' | 'center' | 'right' = 'center'): Layer {
  return { kind: 'logo', id: 'logo', label: 'Promotion logo', role: 'logo', box: b, align };
}
function shade(id: string, b: Box, color: string, from: number): Layer {
  return {
    kind: 'shape', id, label: 'Shade', role: 'decor', background: true,
    draw(ctx) {
      const g = ctx.createLinearGradient(0, b.y, 0, b.y + b.h);
      g.addColorStop(0, alpha(color, 0));
      g.addColorStop(from, alpha(color, 0.86));
      g.addColorStop(1, alpha(color, 0.97));
      ctx.fillStyle = g;
      ctx.fillRect(b.x, b.y, b.w, b.h);
    },
  };
}
function rule(id: string, x: number, y: number, w: number, color: string, h = 2): Layer {
  return {
    kind: 'shape', id, label: 'Rule', role: 'meta',
    draw(ctx) {
      const g = ctx.createLinearGradient(x, 0, x + w, 0);
      g.addColorStop(0, alpha(color, 0));
      g.addColorStop(0.5, color);
      g.addColorStop(1, alpha(color, 0));
      ctx.fillStyle = g;
      ctx.fillRect(x, y, w, h);
    },
  };
}

/** The "VS" lock-up between two names. */
function versus(c: LayoutCtx, f: Frame, b: Box): Layer[] {
  const { theme, p } = c;
  const t = textMaker(c, f);
  const color = theme.id === 'main-event' ? p.brand.primary : p.brand.text;
  const vs = t.name('vs', 'VS', 'vs', b, theme.metal ? 'vs.' : 'vs', {
    font: theme.accentFont, maxLines: 1, minSize: 10, metal: theme.metal,
    color: theme.id === 'main-event' ? p.brand.text : color,
    plate: theme.id === 'main-event' ? { color: p.brand.primary, tilt: -0.04 } : theme.plates ? { color: p.brand.primary, rough: true, tilt: -0.07 } : undefined,
    shadow: false,
  });
  if (theme.plates || theme.id === 'main-event') vs.color = inkOn(p.brand.primary);
  const gap = b.h * 1.5, side = (Math.min(f.w * 0.62, b.w) - gap) / 2;
  const cx = b.x + b.w / 2;
  return theme.plates ? [vs] : [
    rule('rule-l', cx - gap / 2 - side, b.y + b.h / 2, side, theme.metal ? p.brand.accent : alpha(p.brand.text, 0.6)),
    rule('rule-r', cx + gap / 2, b.y + b.h / 2, side, theme.metal ? p.brand.accent : alpha(p.brand.text, 0.6)),
    vs,
  ];
}

function namePlate(c: LayoutCtx, i: 0 | 1): TextLayer['plate'] {
  if (!c.theme.plates) return undefined;
  return { color: i ? '#efece4' : '#0c0c0c', rough: true, tilt: i ? 0.018 : -0.022 };
}

/** A side's name, with member names underneath when a team name is used. */
function nameBlock(c: LayoutCtx, f: Frame, side: Side, i: 0 | 1, b: Box, align: 'left' | 'center' | 'right' = 'center'): Layer[] {
  const t = textMaker(c, f);
  const team = side.teamName.trim();
  const sub = team && side.wrestlers.length > 1;
  const subH = sub ? Math.max(24 * f.u, b.h * 0.22) : 0;
  const plate = namePlate(c, i);
  const out: Layer[] = [
    t.name(`name-${i}`, `Name ${i ? 'B' : 'A'}`, i ? 'nameB' : 'nameA', box(b.x, b.y, b.w, b.h - subH), sideName(side), {
      align, plate, color: plate && i ? '#0c0c0c' : c.p.brand.text,
    }),
  ];
  if (sub)
    out.push(t.meta(`members-${i}`, `Members ${i ? 'B' : 'A'}`, box(b.x, b.y + b.h - subH + 3, b.w, subH - 3),
      side.wrestlers.map(w => w.name || 'TBA').join(' & '), { align, size: 26, role: i ? 'nameB' : 'nameA' }));
  return out;
}

function matchCard(c: LayoutCtx, m: Match): Layer[] {
  const f = frame(c), t = textMaker(c, f), { W, H, u } = f, { p, theme } = c;
  const kicker = kickerText(m);
  const kickerOpts: TextOpts = theme.plates
    ? { plate: { color: p.brand.text, rough: true }, color: inkOn(p.brand.text), shadow: false }
    : { metal: theme.metal, color: theme.metal ? p.brand.accent : p.brand.text };
  if (f.wide) {
    const sw = W * 0.37;
    const slotA = box(0, f.y, sw, H - f.y), slotB = box(W - sw, f.y, sw, H - f.y);
    const cx = W * 0.295, cw = W * 0.41;
    return [
      ...sidePhotos(m.sides[0], 0, slotA, { fadeBottom: 0.22, fadeRight: 0.28 }),
      ...sidePhotos(m.sides[1], 1, slotB, { fadeBottom: 0.22, fadeLeft: 0.28 }),
      logo(box(cx, f.y + 14 * u, cw, H * 0.13)),
      t.meta('kicker', 'Championship / match', box(cx, H * 0.215, cw, H * 0.05), kicker, { size: 34, ...kickerOpts }),
      ...nameBlock(c, f, m.sides[0], 0, box(cx, H * 0.29, cw, H * 0.2)),
      ...versus(c, f, box(cx, H * 0.512, cw, H * 0.08)),
      ...nameBlock(c, f, m.sides[1], 1, box(cx, H * 0.615, cw, H * 0.2)),
      t.meta('type', 'Stipulation', box(cx, H * 0.845, cw, H * 0.04), typeText(m), { size: 28 }),
      t.meta('footer', 'Date & venue', box(cx - W * 0.06, f.b - H * 0.05, cw + W * 0.12, H * 0.035), whenWhere(p), { size: 24 }),
    ];
  }
  const nameH = H * (f.story ? 0.088 : H > W ? 0.1 : 0.115);
  const vsH = H * (f.story ? 0.032 : 0.042);
  const footY = f.b - 30 * u;
  const typeY = footY - 48 * u;
  const bY = typeY - 12 * u - nameH;
  const vsY = bY - 14 * u - vsH;
  const aY = vsY - 14 * u - nameH;
  const kickY = aY - 56 * u;
  const logoH = H * (f.story ? 0.085 : 0.11);
  const top = f.y + logoH + 6 * u;
  const slotH = aY + nameH * 0.45 - top;
  const slotW = W * (f.story || m.type === 'tag' ? 0.6 : 0.54);
  return [
    ...sidePhotos(m.sides[0], 0, box(0, top, slotW, slotH), { fadeBottom: 0.34, fadeRight: 0.16 }),
    ...sidePhotos(m.sides[1], 1, box(W - slotW, top, slotW, slotH), { fadeBottom: 0.34, fadeLeft: 0.3 }),
    shade('shade', box(0, kickY - H * 0.14, W, H - (kickY - H * 0.14)), p.brand.background, 0.55),
    logo(box(f.x, f.y + (theme.metal ? 16 * u : 0), f.w, logoH)),
    t.meta('kicker', 'Championship / match', box(f.x + 20 * u, kickY, f.w - 40 * u, 36 * u), kicker, { size: 32, ...kickerOpts }),
    ...nameBlock(c, f, m.sides[0], 0, box(f.x + 14 * u, aY, f.w - 28 * u, nameH)),
    ...versus(c, f, box(f.x, vsY, f.w, vsH)),
    ...nameBlock(c, f, m.sides[1], 1, box(f.x + 14 * u, bY, f.w - 28 * u, nameH)),
    t.meta('type', 'Stipulation', box(f.x + 20 * u, typeY, f.w - 40 * u, 30 * u), typeText(m), { size: 26, color: theme.metal ? p.brand.accent : p.brand.text }),
    t.meta('footer', 'Date & venue', box(f.x + 20 * u, footY - 4 * u, f.w - 40 * u, 28 * u), whenWhere(p), { size: 25 }),
  ];
}

function winner(c: LayoutCtx, m: Match): Layer[] {
  const f = frame(c), t = textMaker(c, f), { W, H, u } = f, { p, theme } = c;
  const w = (m.winner ?? 0) as 0 | 1;
  const win = m.sides[w], lose = m.sides[1 - w];
  const head = m.newChampion && m.championship ? (win.wrestlers.length > 1 ? 'New Champions' : 'New Champion') : win.wrestlers.length > 1 ? 'Winners' : 'Winner';
  const headOpts: TextOpts = {
    role: 'headline', maxLines: 1, metal: theme.metal, color: theme.plates ? inkOn(p.brand.primary) : p.brand.text,
    plate: theme.plates ? { color: p.brand.primary, rough: true, tilt: -0.03 } : undefined,
  };
  const def = `def. ${sideName(lose)}`;
  if (f.wide) {
    const slot = box(W * 0.46, f.y, W * 0.54 - f.m, H - f.y);
    const cw = W * 0.45;
    return [
      ...sidePhotos(win, 0, slot, { fadeBottom: 0.2, fadeLeft: 0.2 }),
      logo(box(f.x + 30 * u, f.y + 20 * u, cw, H * 0.13), 'left'),
      t.name('headline', 'Headline', 'headline', box(f.x + 30 * u, H * 0.26, cw, H * 0.2), head, { ...headOpts, align: 'left' }),
      ...nameBlock(c, f, win, 0, box(f.x + 30 * u, H * 0.49, cw, H * 0.22), 'left'),
      t.meta('def', 'Defeated', box(f.x + 30 * u, H * 0.735, cw, H * 0.045), def, { size: 34, align: 'left' }),
      t.meta('kicker', 'Championship', box(f.x + 30 * u, H * 0.79, cw, H * 0.04), join(m.championship, m.stipulation), { size: 26, align: 'left', color: theme.metal ? p.brand.accent : p.brand.text }),
      t.meta('footer', 'Event', box(f.x + 30 * u, f.b - H * 0.05, cw, H * 0.035), join(p.event.title, formatDate(p.event.date)), { size: 22, align: 'left' }),
    ];
  }
  const nameH = H * 0.11, headH = H * (f.story ? 0.08 : 0.1);
  const footY = f.b - 30 * u, kickY = footY - 44 * u, defY = kickY - 46 * u;
  const nameY = defY - 14 * u - nameH, headY = nameY - 16 * u - headH;
  const logoH = H * (f.story ? 0.085 : 0.11);
  const top = f.y + logoH;
  return [
    ...sidePhotos(win, 0, box(W * 0.06, top, W * 0.88, nameY + nameH * 0.3 - top), { fadeBottom: 0.36 }),
    shade('shade', box(0, headY - H * 0.14, W, H - (headY - H * 0.14)), p.brand.background, 0.5),
    logo(box(f.x, f.y + (theme.metal ? 16 * u : 0), f.w, logoH)),
    t.name('headline', 'Headline', 'headline', box(f.x + 14 * u, headY, f.w - 28 * u, headH), head, headOpts),
    ...nameBlock(c, f, win, 0, box(f.x + 14 * u, nameY, f.w - 28 * u, nameH)),
    t.meta('def', 'Defeated', box(f.x + 20 * u, defY, f.w - 40 * u, 34 * u), def, { size: 30 }),
    t.meta('kicker', 'Championship', box(f.x + 20 * u, kickY, f.w - 40 * u, 30 * u), join(m.championship, m.stipulation), { size: 25, tracking: theme.metaTracking * 0.35, color: theme.metal ? p.brand.accent : p.brand.text }),
    t.meta('footer', 'Event', box(f.x + 20 * u, footY, f.w - 40 * u, 26 * u), join(p.event.title, formatDate(p.event.date)), { size: 21 }),
  ];
}

function headliners(m: Match | undefined, slotA: Box, slotB: Box, extra = {}): Layer[] {
  if (!m) return [];
  return [
    ...sidePhotos(m.sides[0], 0, slotA, { fadeBottom: 0.34, fadeRight: 0.16, ...extra }),
    ...sidePhotos(m.sides[1], 1, slotB, { fadeBottom: 0.34, fadeLeft: 0.16, ...extra }),
  ];
}

function poster(c: LayoutCtx): Layer[] {
  const f = frame(c), t = textMaker(c, f), { W, H, u } = f, { p, theme } = c;
  const me = mainEvent(p);
  const rest = p.matches.filter(m => m !== me);
  const titleOpts: TextOpts = {
    role: 'headline', metal: theme.metal, maxLines: 2, color: theme.plates ? '#0c0c0c' : p.brand.text,
    plate: theme.plates ? { color: '#efece4', rough: true, tilt: -0.015 } : undefined,
  };
  const list = (area: Box, rows: number, cols: number): Layer[] => {
    const rh = Math.min(area.h / Math.max(rows, 1), 54 * u), cw = area.w / cols;
    return rest.map((m, i) =>
      t.meta(`under-${m.id}`, `Undercard ${i + 1}`, box(area.x + (i % cols) * cw + 8 * u, area.y + Math.floor(i / cols) * rh, cw - 16 * u, rh * 0.82),
        matchTitle(m), { size: 34, minSize: 15 * u, tracking: theme.metaTracking * 0.2 }));
  };
  const mainLine = me ? matchTitle(me) : '';
  const mainKick = me ? join('Main Event', me.championship, me.stipulation) : '';
  if (f.wide) {
    const sw = W * 0.31;
    const rx = W * 0.57, rw = W - rx - f.m - 20 * u;
    const cols = rest.length > 6 ? 2 : 1;
    const rows = Math.ceil(rest.length / cols);
    return [
      ...headliners(me, box(0, f.y, sw, H - f.y), box(W * 0.25, f.y, sw, H - f.y)),
      logo(box(rx, f.y + 20 * u, rw, H * 0.11)),
      t.name('title', 'Event title', 'headline', box(rx, H * 0.18, rw, H * 0.22), p.event.title, titleOpts),
      t.meta('date', 'Date', box(rx, H * 0.425, rw, H * 0.04), join(formatDate(p.event.date), p.event.time), { size: 30 }),
      t.meta('main-kicker', 'Main event label', box(rx, H * 0.51, rw, H * 0.032), mainKick, { size: 24, tracking: theme.metaTracking * 0.3, color: theme.metal ? p.brand.accent : p.brand.text }),
      t.name('main', 'Main event', 'nameA', box(rx, H * 0.55, rw, H * 0.12), mainLine, { maxLines: 2 }),
      rule('rule-u', rx, H * 0.695, rw, alpha(theme.metal ? p.brand.accent : p.brand.text, 0.7)),
      ...list(box(rx, H * 0.715, rw, H * 0.17), rows, cols),
      t.meta('footer', 'Venue', box(rx, f.b - H * 0.045, rw, H * 0.035), join(p.event.venue, p.event.city, p.event.broadcast), { size: 22 }),
    ];
  }
  const cols = rest.length > (f.story ? 7 : 3) ? 2 : 1;
  const rows = Math.ceil(rest.length / cols);
  const rowH = 50 * u;
  const footY = f.b - 30 * u;
  const listH = Math.min(rows * rowH, H * (f.story ? 0.22 : 0.2));
  const listY = footY - 14 * u - listH;
  const mainH = H * 0.075;
  const mainY = listY - 22 * u - mainH;
  const kickY = mainY - 38 * u;
  const logoH = H * (f.story ? 0.07 : 0.085);
  const titleY = f.y + logoH + 14 * u, titleH = H * (f.story ? 0.13 : 0.15);
  const dateY = titleY + titleH + 12 * u;
  const top = dateY + 24 * u;
  return [
    ...headliners(me, box(0, top, W * 0.54, mainY + mainH * 0.2 - top), box(W * 0.46, top, W * 0.54, mainY + mainH * 0.2 - top)),
    shade('shade', box(0, kickY - H * 0.12, W, H - (kickY - H * 0.12)), p.brand.background, 0.45),
    logo(box(f.x, f.y + (theme.metal ? 14 * u : 0), f.w, logoH)),
    t.name('title', 'Event title', 'headline', box(f.x + 14 * u, titleY, f.w - 28 * u, titleH), p.event.title, titleOpts),
    t.meta('date', 'Date', box(f.x + 20 * u, dateY, f.w - 40 * u, 34 * u), join(formatDate(p.event.date), p.event.time), { size: 30 }),
    t.meta('main-kicker', 'Main event label', box(f.x + 20 * u, kickY, f.w - 40 * u, 30 * u), mainKick, { size: 27, tracking: theme.metaTracking * 0.35, color: theme.metal ? p.brand.accent : p.brand.text }),
    t.name('main', 'Main event', 'nameA', box(f.x + 14 * u, mainY, f.w - 28 * u, mainH), mainLine, { maxLines: 2 }),
    rule('rule-u', f.x, listY - 12 * u, f.w, alpha(theme.metal ? p.brand.accent : p.brand.text, 0.7)),
    ...list(box(f.x + 10 * u, listY, f.w - 20 * u, listH), rows, cols),
    t.meta('footer', 'Venue', box(f.x + 20 * u, footY, f.w - 40 * u, 28 * u), join(p.event.venue, p.event.city, p.event.broadcast), { size: 22 }),
  ];
}

function countdown(c: LayoutCtx): Layer[] {
  const f = frame(c), t = textMaker(c, f), { W, H, u } = f, { p, theme } = c;
  const me = mainEvent(p);
  const label = p.countdownLabel || 'Tonight';
  const big: TextOpts = {
    role: 'headline', metal: theme.metal, maxLines: 2, color: theme.plates ? inkOn(p.brand.primary) : p.brand.text,
    plate: theme.plates ? { color: p.brand.primary, rough: true, tilt: -0.03 } : undefined,
  };
  const matchLine = me ? matchTitle(me) : '';
  if (f.wide) {
    const cw = W * 0.48, x = f.x + 30 * u;
    return [
      ...headliners(me, box(W * 0.48, f.y, W * 0.29, H - f.y), box(W * 0.71, f.y, W * 0.29, H - f.y)),
      logo(box(x, f.y + 20 * u, cw, H * 0.12), 'left'),
      t.name('headline', 'Countdown word', 'headline', box(x, H * 0.23, cw, H * 0.32), label, { ...big, align: 'left' }),
      t.name('title', 'Event title', 'nameA', box(x, H * 0.58, cw, H * 0.12), p.event.title, { align: 'left' }),
      t.meta('main', 'Main event', box(x, H * 0.725, cw, H * 0.04), matchLine, { size: 36, align: 'left', tracking: 0.04 }),
      t.meta('date', 'Date', box(x, H * 0.8, cw, H * 0.045), join(formatDate(p.event.date), p.event.time), { size: 32, align: 'left', color: theme.metal ? p.brand.accent : p.brand.text }),
      t.meta('footer', 'Venue', box(x, f.b - H * 0.06, cw, H * 0.035), join(p.event.venue, p.event.city, p.event.broadcast), { size: 23, align: 'left' }),
    ];
  }
  const footY = f.b - 30 * u, dateY = footY - 52 * u, mainY = dateY - 46 * u;
  const titleH = H * 0.085, titleY = mainY - 14 * u - titleH;
  const bigH = H * (f.story ? 0.13 : 0.165), bigY = titleY - 20 * u - bigH;
  const logoH = H * (f.story ? 0.085 : 0.11), top = f.y + logoH;
  const slotH = bigY + bigH * 0.45 - top;
  return [
    ...headliners(me, box(0, top, W * 0.54, slotH), box(W * 0.46, top, W * 0.54, slotH)),
    shade('shade', box(0, bigY - H * 0.14, W, H - (bigY - H * 0.14)), p.brand.background, 0.45),
    logo(box(f.x, f.y + (theme.metal ? 16 * u : 0), f.w, logoH)),
    t.name('headline', 'Countdown word', 'headline', box(f.x + 14 * u, bigY, f.w - 28 * u, bigH), label, big),
    t.name('title', 'Event title', 'nameA', box(f.x + 14 * u, titleY, f.w - 28 * u, titleH), p.event.title),
    t.meta('main', 'Main event', box(f.x + 20 * u, mainY, f.w - 40 * u, 32 * u), matchLine, { size: 32, tracking: 0.04 }),
    t.meta('date', 'Date', box(f.x + 20 * u, dateY, f.w - 40 * u, 38 * u), join(formatDate(p.event.date), p.event.time), { size: 32, color: theme.metal ? p.brand.accent : p.brand.text }),
    t.meta('footer', 'Venue', box(f.x + 20 * u, footY, f.w - 40 * u, 28 * u), join(p.event.venue, p.event.city, p.event.broadcast), { size: 22 }),
  ];
}

export function layout(c: LayoutCtx): Layer[] {
  const { p, g } = c;
  if (g.template === 'poster') return poster(c);
  if (g.template === 'countdown') return countdown(c);
  const m = p.matches.find(x => x.id === g.matchId) ?? p.matches[0];
  if (!m) return [];
  return g.template === 'winner' ? winner(c, m) : matchCard(c, m);
}
