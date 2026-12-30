export type FormatId = 'portrait' | 'square' | 'story' | 'wide';
export type ThemeId = 'main-event' | 'underground' | 'championship';
export type TemplateId = 'singles' | 'tag' | 'poster' | 'winner' | 'countdown';

export const FORMATS: Record<FormatId, { w: number; h: number; label: string }> = {
  portrait: { w: 1080, h: 1350, label: 'Portrait 4:5' },
  square: { w: 1080, h: 1080, label: 'Square 1:1' },
  story: { w: 1080, h: 1920, label: 'Story 9:16' },
  wide: { w: 1920, h: 1080, label: 'Broadcast 16:9' },
};
export const FORMAT_IDS = Object.keys(FORMATS) as FormatId[];

export interface Wrestler { id: string; name: string; assetId?: string }
export interface Side { teamName: string; wrestlers: Wrestler[] }
export interface Match {
  id: string;
  type: 'singles' | 'tag';
  championship: string;
  stipulation: string;
  sides: [Side, Side];
  winner: 0 | 1 | null;
  newChampion: boolean;
}
export interface Brand {
  name: string;
  logoAssetId?: string;
  primary: string;
  secondary: string;
  accent: string;
  text: string;
  background: string;
}
export interface EventInfo {
  title: string;
  date: string;
  time: string;
  venue: string;
  city: string;
  broadcast: string;
}
export interface LayerOverride {
  dx?: number; dy?: number; scale?: number; hidden?: boolean;
  align?: 'left' | 'center' | 'right';
  zoom?: number; panX?: number; panY?: number; flip?: boolean;
}
export interface GraphicOverride {
  theme?: ThemeId;
  text?: Record<string, string>;
  color?: Record<string, string>;
  formats?: Partial<Record<FormatId, Record<string, LayerOverride>>>;
}
export interface Project {
  schema: 1;
  id: string;
  updatedAt: number;
  event: EventInfo;
  brand: Brand;
  theme: ThemeId;
  matches: Match[];
  mainEventId?: string;
  countdownLabel: string;
  safeMargin: number; // fraction of the short edge
  fonts: { headline?: string }; // user-installed font family
  overrides: Record<string, GraphicOverride>;
}
export interface AssetMeta {
  id: string;
  name: string;
  mime: string;
  width: number;
  height: number;
  hasAlpha: boolean;
  /** Subject bounds of a cutout, normalised 0..1 */
  bbox: { x: number; y: number; w: number; h: number };
  /** Face point, normalised 0..1. Crops keep this visible. */
  focal: { x: number; y: number };
}

export const uid = () =>
  globalThis.crypto?.randomUUID?.() ?? Date.now().toString(36) + Math.random().toString(36).slice(2, 10);

export const newWrestler = (name = ''): Wrestler => ({ id: uid(), name });
export function newMatch(type: 'singles' | 'tag' = 'singles'): Match {
  const n = type === 'tag' ? 2 : 1;
  const side = (): Side => ({ teamName: '', wrestlers: Array.from({ length: n }, () => newWrestler()) });
  return { id: uid(), type, championship: '', stipulation: '', sides: [side(), side()], winner: null, newChampion: false };
}
export function setMatchType(m: Match, type: 'singles' | 'tag'): Match {
  const n = type === 'tag' ? 2 : 1;
  const sides = m.sides.map(s => ({
    ...s,
    wrestlers: Array.from({ length: n }, (_, i) => s.wrestlers[i] ?? newWrestler()),
  })) as [Side, Side];
  return { ...m, type, sides };
}
export function newProject(): Project {
  return {
    schema: 1, id: uid(), updatedAt: Date.now(),
    event: { title: 'Untitled Event', date: '', time: '', venue: '', city: '', broadcast: '' },
    brand: { name: '', primary: '#c8102e', secondary: '#1d3557', accent: '#c9a86a', text: '#f5f5f2', background: '#090909' },
    theme: 'main-event', matches: [newMatch()], countdownLabel: 'TONIGHT', safeMargin: 0.05, fonts: {}, overrides: {},
  };
}

export const sideName = (s: Side) =>
  s.teamName.trim() || s.wrestlers.map(w => w.name.trim() || 'TBA').join(' & ');
export const matchTitle = (m: Match) => `${sideName(m.sides[0])} vs ${sideName(m.sides[1])}`;
export const mainEvent = (p: Project): Match | undefined =>
  p.matches.find(m => m.id === p.mainEventId) ?? p.matches[p.matches.length - 1];

export interface Graphic {
  key: string;
  template: TemplateId;
  matchId?: string;
  label: string;
}
/** Every graphic is derived from event data, so the whole card stays in sync. */
export function listGraphics(p: Project): Graphic[] {
  const out: Graphic[] = [];
  p.matches.forEach((m, i) => {
    out.push({ key: `${m.id}:announce`, template: m.type === 'tag' ? 'tag' : 'singles', matchId: m.id, label: `Match ${i + 1} · ${matchTitle(m)}` });
    if (m.winner !== null)
      out.push({ key: `${m.id}:winner`, template: 'winner', matchId: m.id, label: `Winner ${i + 1} · ${sideName(m.sides[m.winner])}` });
  });
  out.push({ key: 'event:poster', template: 'poster', label: 'Main event poster' });
  out.push({ key: 'event:countdown', template: 'countdown', label: 'Countdown / Tonight' });
  return out;
}

export function formatDate(iso: string) {
  const m = /^(\d{4})-(\d{2})-(\d{2})$/.exec(iso);
  if (!m) return iso;
  const d = new Date(Date.UTC(+m[1], +m[2] - 1, +m[3]));
  return d.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric', timeZone: 'UTC' }).replace(/,/g, '');
}
