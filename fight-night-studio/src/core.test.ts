import { describe, expect, it } from 'vitest';
import { exportPath, slug } from './export';
import { listGraphics, newMatch, newProject, setMatchType } from './model';
import { placePortrait } from './render/geometry';
import { fitText, LINE, type Measure } from './render/text';

const measure: Measure = (t, size) => t.length * size * 0.55;

describe('text fitting', () => {
  const cases = ['Bo', 'Rex Calloway', 'Bartholomew Montgomery-Kingsley the Third', 'Supercalifragilisticexpialidociouslongsingleword', 'A B C D E F G H I J K L'];
  for (const text of cases)
    for (const [w, h] of [[1000, 130], [300, 60], [768, 216]])
      it(`never overflows: "${text}" in ${w}×${h}`, () => {
        const fit = fitText(measure, text, w, h, h, 2);
        expect(Math.max(...fit.lines.map(l => measure(l, fit.size)))).toBeLessThanOrEqual(w + 0.01);
        expect(fit.size * LINE * fit.lines.length).toBeLessThanOrEqual(h + 0.01);
        expect(fit.lines.join(' ')).toBe(text);
      });
});

describe('portrait placement', () => {
  const slot = { x: 0, y: 100, w: 540, h: 800 };
  const asset = (width: number, height: number, hasAlpha = false, focal = { x: 0.5, y: 0.26 }) =>
    ({ id: 'a', name: 'a', mime: 'image/png', width, height, hasAlpha, bbox: { x: 0.1, y: 0.05, w: 0.8, h: 0.95 }, focal });
  for (const [w, h] of [[3000, 2000], [1200, 1800], [240, 320], [4000, 800]]) {
    it(`covers the slot without stretching ${w}×${h}`, () => {
      const r = placePortrait(asset(w, h), slot);
      expect(r.w / r.h).toBeCloseTo(w / h, 6);
      expect(r.x).toBeLessThanOrEqual(slot.x);
      expect(r.y).toBeLessThanOrEqual(slot.y);
      expect(r.x + r.w).toBeGreaterThanOrEqual(slot.x + slot.w - 0.01);
      expect(r.y + r.h).toBeGreaterThanOrEqual(slot.y + slot.h - 0.01);
    });
    it(`keeps a cutout's head inside the slot ${w}×${h}`, () => {
      const r = placePortrait(asset(w, h, true), slot, { zoom: 1.6 });
      expect(r.y + 0.05 * r.h).toBeGreaterThanOrEqual(slot.y);
    });
  }
  it('keeps an off-centre face in a wide photo visible', () => {
    const a = asset(3000, 2000, false, { x: 0.85, y: 0.3 });
    const r = placePortrait(a, slot);
    const fx = r.x + a.focal.x * r.w;
    expect(fx).toBeGreaterThan(slot.x);
    expect(fx).toBeLessThan(slot.x + slot.w);
  });
});

describe('card and export naming', () => {
  it('derives one announcement per match plus event graphics and winners', () => {
    const p = newProject();
    p.matches = [newMatch(), newMatch('tag')];
    p.matches[1].winner = 0;
    expect(listGraphics(p).map(g => g.template)).toEqual(['singles', 'tag', 'winner', 'poster', 'countdown']);
  });
  it('keeps names when switching between singles and tag', () => {
    const m = newMatch();
    m.sides[0].wrestlers[0].name = 'Keep';
    const t = setMatchType(m, 'tag');
    expect(t.sides[0].wrestlers.map(w => w.name)).toEqual(['Keep', '']);
    expect(setMatchType(t, 'singles').sides[0].wrestlers).toHaveLength(1);
  });
  it('builds safe, organised paths', () => {
    const p = newProject();
    p.event.title = 'Café / Brawl: #3';
    expect(slug(p.event.title)).toBe('cafe-brawl-3');
    expect(slug('../..')).toBe('untitled');
    const g = listGraphics(p)[0];
    expect(exportPath(p, g, 'underground', 'story', 'png'))
      .toBe('cafe-brawl-3/01_tba-vs-tba/singles/underground/1080x1920/cafe-brawl-3_01_singles_underground_1080x1920.png');
  });
});
