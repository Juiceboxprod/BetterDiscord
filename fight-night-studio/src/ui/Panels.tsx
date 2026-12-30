import { useEffect, useState } from 'react';
import { matchTitle, newMatch, setMatchType, type Brand, type EventInfo, type Match, type Project, type Wrestler } from '../model';
import type { AssetMap } from '../render/images';
import { THEMES } from '../render/themes';
import { Field, FileButton, Segmented } from './common';

export interface PanelProps {
  p: Project;
  assets: AssetMap;
  fonts: string[];
  update: (fn: (p: Project) => Project) => void;
  upload: (file: File, apply: (assetId: string) => (p: Project) => Project) => void;
  onFont: (file: File) => void;
  onSelectMatch: (id: string) => void;
  activeMatch?: string;
}

const IMAGES = 'image/png,image/jpeg,image/webp,image/svg+xml';

export function EventPanel({ p, update }: PanelProps) {
  const set = (k: keyof EventInfo) => (v: string) => update(q => ({ ...q, event: { ...q.event, [k]: v } }));
  return (
    <div className="stack">
      <Field label="Event title" value={p.event.title} onChange={set('title')} />
      <Field label="Date" type="date" value={p.event.date} onChange={set('date')} />
      <Field label="Time" value={p.event.time} onChange={set('time')} placeholder="Bell 7:30 PM" />
      <Field label="Venue" value={p.event.venue} onChange={set('venue')} />
      <Field label="City" value={p.event.city} onChange={set('city')} />
      <Field label="Broadcast (optional)" value={p.event.broadcast} onChange={set('broadcast')} placeholder="Streaming live on…" />
      <Field label="Countdown headline" value={p.countdownLabel} onChange={v => update(q => ({ ...q, countdownLabel: v }))} placeholder="Tonight, 3 Days…" />
    </div>
  );
}

export function BrandPanel({ p, assets, fonts, update, upload, onFont }: PanelProps) {
  const set = (k: keyof Brand) => (v: string) => update(q => ({ ...q, brand: { ...q.brand, [k]: v } }));
  const logo = p.brand.logoAssetId ? assets.get(p.brand.logoAssetId) : undefined;
  const colors: [keyof Brand, string][] = [['primary', 'Primary'], ['secondary', 'Secondary'], ['accent', 'Metal accent'], ['text', 'Text'], ['background', 'Background']];
  return (
    <div className="stack">
      <p className="hint">This styles the graphics you export. It is separate from the studio's own look.</p>
      <Field label="Promotion name" value={p.brand.name} onChange={set('name')} />
      <div className="row">
        <FileButton accept={IMAGES} onFiles={([f]) => upload(f, id => q => ({ ...q, brand: { ...q.brand, logoAssetId: id } }))}>
          {logo ? 'Replace logo' : 'Upload logo'}
        </FileButton>
        {logo && <button type="button" className="btn ghost" onClick={() => update(q => ({ ...q, brand: { ...q.brand, logoAssetId: undefined } }))}>Remove</button>}
      </div>
      {logo && <p className="hint">{logo.meta.name} · {logo.meta.width}×{logo.meta.height}{logo.meta.hasAlpha ? ' · transparent' : ' · no transparency'}</p>}
      <div className="swatches">
        {colors.map(([k, name]) => (
          <label key={k}><input type="color" value={p.brand[k] as string} onChange={e => set(k)(e.target.value)} /><span>{name}</span></label>
        ))}
      </div>
      <label className="field">
        <span>Headline font</span>
        <select value={p.fonts.headline ?? ''} onChange={e => update(q => ({ ...q, fonts: { headline: e.target.value || undefined } }))}>
          <option value="">Theme default</option>
          {[...new Set([...fonts, ...(p.fonts.headline ? [p.fonts.headline] : [])])].map(f => <option key={f} value={f}>{f}{fonts.includes(f) ? '' : ' (not installed)'}</option>)}
        </select>
      </label>
      <FileButton accept=".ttf,.otf,.woff,.woff2" onFiles={([f]) => onFont(f)}>Add your own font…</FileButton>
      <p className="hint">Only add fonts you are licensed to use. Fonts stay on this computer and are not packed into project files.</p>
      <label className="field">
        <span>Safe margin · {Math.round(p.safeMargin * 100)}%</span>
        <input type="range" min={0.02} max={0.1} step={0.005} value={p.safeMargin} onChange={e => update(q => ({ ...q, safeMargin: +e.target.value }))} />
      </label>
    </div>
  );
}

function WrestlerRow({ w, assets, onName, onFile, onClear }: {
  w: Wrestler; assets: AssetMap; onName: (v: string) => void; onFile: (f: File) => void; onClear: () => void;
}) {
  const a = w.assetId ? assets.get(w.assetId) : undefined;
  return (
    <div className="wrestler">
      <FileButton accept={IMAGES} className={`thumb ${a ? 'has' : ''}`} onFiles={([f]) => onFile(f)}>
        {a ? <Thumb bitmap={a.bitmap} /> : <span>＋<small>photo</small></span>}
      </FileButton>
      <input aria-label="Wrestler name" value={w.name} placeholder="Wrestler name" onChange={e => onName(e.target.value)} />
      {a && <button type="button" className="icon" title="Remove portrait" onClick={onClear}>×</button>}
    </div>
  );
}
function Thumb({ bitmap }: { bitmap: ImageBitmap }) {
  return (
    <canvas width={88} height={88} ref={c => {
      if (!c) return;
      const g = c.getContext('2d')!;
      const k = Math.max(88 / bitmap.width, 88 / bitmap.height);
      g.clearRect(0, 0, 88, 88);
      g.drawImage(bitmap, (88 - bitmap.width * k) / 2, 0, bitmap.width * k, bitmap.height * k);
    }} />
  );
}

export function CardPanel({ p, assets, update, upload, onSelectMatch, activeMatch }: PanelProps) {
  const [open, setOpen] = useState<string | undefined>(activeMatch ?? p.matches[0]?.id);
  useEffect(() => { if (activeMatch) setOpen(activeMatch); }, [activeMatch]);
  const edit = (id: string, fn: (m: Match) => Match) => update(q => ({ ...q, matches: q.matches.map(m => (m.id === id ? fn(m) : m)) }));
  const editSide = (id: string, s: number, fn: (x: Match['sides'][0]) => Match['sides'][0]) =>
    edit(id, m => ({ ...m, sides: m.sides.map((x, i) => (i === s ? fn(x) : x)) as Match['sides'] }));
  const move = (i: number, d: number) => update(q => {
    const list = [...q.matches];
    const j = i + d;
    if (j < 0 || j >= list.length) return q;
    [list[i], list[j]] = [list[j], list[i]];
    return { ...q, matches: list };
  });
  const add = (type: 'singles' | 'tag') => {
    const m = newMatch(type);
    update(q => ({ ...q, matches: [...q.matches, m] }));
    setOpen(m.id);
    onSelectMatch(m.id);
  };
  const mainId = p.mainEventId && p.matches.some(m => m.id === p.mainEventId) ? p.mainEventId : p.matches.at(-1)?.id;
  return (
    <div className="stack">
      {p.matches.map((m, i) => (
        <section key={m.id} className={`match ${open === m.id ? 'open' : ''}`}>
          <button type="button" className="match-head" aria-expanded={open === m.id}
            onClick={() => { setOpen(open === m.id ? undefined : m.id); onSelectMatch(m.id); }}>
            <b>{String(i + 1).padStart(2, '0')}</b>
            <span>{matchTitle(m)}</span>
            {m.id === mainId && <i>Main</i>}
          </button>
          {open === m.id && (
            <div className="stack body">
              <Segmented label="Match type" value={m.type} options={[['singles', 'Singles'], ['tag', 'Tag team']]} onChange={t => edit(m.id, x => setMatchType(x, t))} />
              {m.sides.map((s, si) => (
                <div key={si} className="side">
                  <h4>{si ? 'Side B' : 'Side A'}</h4>
                  {m.type === 'tag' && <Field label="Team name (optional)" value={s.teamName} onChange={v => editSide(m.id, si, x => ({ ...x, teamName: v }))} />}
                  {s.wrestlers.map((w, wi) => {
                    const setW = (patch: Partial<Wrestler>) => (x: Match['sides'][0]) => ({ ...x, wrestlers: x.wrestlers.map((y, k) => (k === wi ? { ...y, ...patch } : y)) });
                    return (
                      <WrestlerRow key={w.id} w={w} assets={assets}
                        onName={v => editSide(m.id, si, setW({ name: v }))}
                        onClear={() => editSide(m.id, si, setW({ assetId: undefined }))}
                        onFile={f => upload(f, assetId => q => ({
                          ...q,
                          matches: q.matches.map(mm => mm.id !== m.id ? mm : { ...mm, sides: mm.sides.map((x, k) => (k === si ? setW({ assetId })(x) : x)) as Match['sides'] }),
                        }))} />
                    );
                  })}
                </div>
              ))}
              <Field label="Championship (optional)" value={m.championship} onChange={v => edit(m.id, x => ({ ...x, championship: v }))} />
              <Field label="Stipulation (optional)" value={m.stipulation} onChange={v => edit(m.id, x => ({ ...x, stipulation: v }))} />
              <label className="field">
                <span>Result (adds a winner graphic)</span>
                <select value={m.winner ?? ''} onChange={e => edit(m.id, x => ({ ...x, winner: e.target.value === '' ? null : (+e.target.value as 0 | 1) }))}>
                  <option value="">Not decided</option>
                  <option value="0">Side A wins</option>
                  <option value="1">Side B wins</option>
                </select>
              </label>
              {m.winner !== null && m.championship && (
                <label className="check"><input type="checkbox" checked={m.newChampion} onChange={e => edit(m.id, x => ({ ...x, newChampion: e.target.checked }))} /> Title changed hands</label>
              )}
              <div className="row wrap">
                <button type="button" className="btn ghost" disabled={m.id === mainId} onClick={() => update(q => ({ ...q, mainEventId: m.id }))}>Make main event</button>
                <button type="button" className="icon" title="Move up" onClick={() => move(i, -1)}>↑</button>
                <button type="button" className="icon" title="Move down" onClick={() => move(i, 1)}>↓</button>
                <button type="button" className="btn danger" disabled={p.matches.length < 2}
                  onClick={() => update(q => ({ ...q, matches: q.matches.filter(x => x.id !== m.id) }))}>Delete</button>
              </div>
            </div>
          )}
        </section>
      ))}
      <div className="row">
        <button type="button" className="btn" onClick={() => add('singles')}>＋ Singles</button>
        <button type="button" className="btn" onClick={() => add('tag')}>＋ Tag team</button>
      </div>
    </div>
  );
}

export function ThemePicker({ value, onChange }: { value: string; onChange: (v: keyof typeof THEMES) => void }) {
  return (
    <div className="themes">
      {Object.values(THEMES).map(t => (
        <button type="button" key={t.id} className={t.id === value ? 'on' : ''} onClick={() => onChange(t.id)}>
          <b style={{ fontFamily: t.display.family, fontWeight: t.display.weight }}>{t.name}</b>
          <span>{t.blurb}</span>
        </button>
      ))}
    </div>
  );
}
