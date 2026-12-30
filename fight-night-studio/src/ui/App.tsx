import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { demoProject } from '../demo';
import { download, slug, stamp } from '../export';
import { installFont, loadFonts } from '../fonts';
import { FORMATS, FORMAT_IDS, listGraphics, newProject, type FormatId, type LayerOverride, type Project } from '../model';
import type { AssetMap } from '../render/images';
import { renderGraphic, type RenderResult } from '../render/render';
import type { Hit } from '../render/scene';
import { placePortrait } from '../render/geometry';
import * as store from '../store';
import { FileButton, Segmented } from './common';
import { ExportDialog } from './ExportDialog';
import { Inspector } from './Inspector';
import { BrandPanel, CardPanel, EventPanel, ThemePicker, type PanelProps } from './Panels';
import { Stage } from './Stage';

type Tab = 'event' | 'brand' | 'card' | 'design';

interface History { past: Project[]; now: Project; future: Project[]; gesture?: string; at: number }

export function App() {
  const assets = useRef<AssetMap>(new Map()).current;
  const [hist, setHist] = useState<History>();
  const [fonts, setFonts] = useState<string[]>([]);
  const [version, setVersion] = useState(0);
  const [tab, setTab] = useState<Tab>('card');
  const [key, setKey] = useState('');
  const [format, setFormat] = useState<FormatId>('portrait');
  const [selected, setSelected] = useState<string>();
  const [result, setResult] = useState<RenderResult>();
  const [guides, setGuides] = useState(false);
  const [transparent, setTransparent] = useState(false);
  const [playing, setPlaying] = useState(false);
  const [facePick, setFacePick] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [library, setLibrary] = useState<Project[]>();
  const [toast, setToast] = useState('');
  const [doomed, setDoomed] = useState<string>();
  const p = hist?.now;

  const notify = (m: string) => { setToast(m); setTimeout(() => setToast(''), 5000); };
  const open = useCallback(async (next: Project) => {
    await store.loadAssets(next, assets);
    await store.put('projects', next.id, next);
    localStorage?.setItem('fns:last', next.id);
    setHist({ past: [], now: next, future: [], at: 0 });
    setKey(listGraphics(next).at(0)?.key ?? '');
    setSelected(undefined);
    setVersion(v => v + 1);
  }, [assets]);

  useEffect(() => {
    (async () => {
      setFonts(await loadFonts());
      let last: Project | undefined;
      try { const id = localStorage.getItem('fns:last'); if (id) last = await store.get<Project>('projects', id); } catch { /* storage blocked */ }
      if (last) return open(last);
      const demo = await demoProject(assets);
      await open(demo);
      setKey(`${demo.mainEventId}:announce`);
    })().catch(e => notify(String(e)));
  }, []);

  /** Edits within one gesture (a drag, typing in a field) undo as one step. */
  const update = useCallback((fn: (p: Project) => Project, gesture?: string) => {
    setHist(h => {
      if (!h) return h;
      const next = { ...fn(h.now), updatedAt: Date.now() };
      const merge = gesture ? gesture === h.gesture : h.gesture === undefined && Date.now() - h.at < 600;
      return { past: merge && h.past.length ? h.past : [...h.past.slice(-80), h.now], now: next, future: [], gesture, at: Date.now() };
    });
  }, []);
  const undo = () => setHist(h => h && h.past.length ? { past: h.past.slice(0, -1), now: h.past.at(-1)!, future: [h.now, ...h.future], at: 0 } : h);
  const redo = () => setHist(h => h && h.future.length ? { past: [...h.past, h.now], now: h.future[0], future: h.future.slice(1), at: 0 } : h);

  // Autosave.
  useEffect(() => {
    if (!p) return;
    const t = setTimeout(() => store.put('projects', p.id, p).catch(() => notify('Autosave failed. Use Save to keep a project file.')), 500);
    return () => clearTimeout(t);
  }, [p]);

  const graphics = useMemo(() => (p ? listGraphics(p) : []), [p]);
  const g = graphics.find(x => x.key === key) ?? graphics[0];

  const onPatch = useCallback((layerId: string, fn: (o: LayerOverride) => LayerOverride, gesture: string) => {
    update(q => {
      const go = q.overrides[g.key] ?? {};
      const layers = go.formats?.[format] ?? {};
      return { ...q, overrides: { ...q.overrides, [g.key]: { ...go, formats: { ...go.formats, [format]: { ...layers, [layerId]: fn(layers[layerId] ?? {}) } } } } };
    }, gesture);
  }, [g?.key, format, update]);

  const upload = async (file: File, apply: (id: string) => (p: Project) => Project) => {
    try {
      const meta = await store.importImage(file, file.name, assets);
      update(apply(meta.id), 'upload' + meta.id);
      setVersion(v => v + 1);
      if (!store.persistent) notify('This browser is not keeping data. Save a project file before closing.');
    } catch (e) { notify(e instanceof Error ? e.message : String(e)); }
  };

  const onFace = (hit: Hit, x: number, y: number) => {
    const [, side, wi] = hit.id.split('-').map(Number);
    const m = p!.matches.find(m => m.id === g.matchId) ?? p!.matches.find(m => m.id === p!.mainEventId) ?? p!.matches.at(-1)!;
    const s = g.template === 'winner' ? (m.winner ?? 0) : side;
    const loaded = assets.get(m.sides[s].wrestlers[wi].assetId ?? '');
    setFacePick(false);
    if (!loaded) return;
    const o = p!.overrides[g.key]?.formats?.[format]?.[hit.id];
    const pl = placePortrait(loaded.meta, hit.box, o);
    const fx = (x - pl.x) / pl.w;
    const focal = { x: Math.min(1, Math.max(0, o?.flip ? 1 - fx : fx)), y: Math.min(1, Math.max(0, (y - pl.y) / pl.h)) };
    loaded.meta = { ...loaded.meta, focal };
    store.get<store.AssetRecord>('assets', loaded.meta.id).then(r => r && store.put('assets', loaded.meta.id, { ...r, meta: loaded.meta }));
    update(q => ({ ...q })); // re-render
    setVersion(v => v + 1);
  };

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const typing = /INPUT|SELECT|TEXTAREA/.test((e.target as HTMLElement).tagName);
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'z' && !typing) { e.preventDefault(); e.shiftKey ? redo() : undo(); }
      if (e.key === 'Escape') { setSelected(undefined); setFacePick(false); }
      const d = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
      if (d && selected && !typing) {
        e.preventDefault();
        const step = e.shiftKey ? 10 : 1;
        onPatch(selected, o => ({ ...o, dx: (o.dx ?? 0) + (d[0] * step) / FORMATS[format].w, dy: (o.dy ?? 0) + (d[1] * step) / FORMATS[format].h }), 'nudge' + selected);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [selected, onPatch, format]);

  if (!p || !g) return <div className="loading">Loading studio…{toast && <p>{toast}</p>}</div>;

  const panel: PanelProps = {
    p, assets, fonts, update, upload, activeMatch: g.matchId,
    onFont: async file => {
      try {
        const family = await installFont(file);
        setFonts(f => [...new Set([...f, family])]);
        update(q => ({ ...q, fonts: { headline: family } }));
        setVersion(v => v + 1);
      } catch (e) { notify(e instanceof Error ? e.message : String(e)); }
    },
    onSelectMatch: id => { setKey(`${id}:announce`); setSelected(undefined); },
  };

  const save = async () => {
    try { await download(await store.packProject(p), `${slug(p.event.title)}_${stamp()}.fightnight`); }
    catch (e) { notify(e instanceof Error ? e.message : String(e)); }
  };
  const openFile = async (f: File) => {
    try { await open(await store.unpackProject(f)); notify(`Opened ${f.name}`); }
    catch (e) { notify(e instanceof Error ? e.message : String(e)); }
  };
  const brandLogo = window.__STUDIO_BRAND__?.logo;

  return (
    <div className="app">
      <header className="top">
        <div className="brand">
          {brandLogo ? <img src={brandLogo} alt="Mad Motion" /> : <strong>MAD MOTION</strong>}
          <span>Fight Night Studio</span>
        </div>
        <div className="actions">
          <button type="button" className="icon" title="Undo" aria-label="Undo" disabled={!hist!.past.length} onClick={undo}>↶</button>
          <button type="button" className="icon" title="Redo" aria-label="Redo" disabled={!hist!.future.length} onClick={redo}>↷</button>
          <button type="button" className="btn ghost" onClick={async () => setLibrary((await store.all<Project>('projects')).sort((a, b) => b.updatedAt - a.updatedAt))}>Events</button>
          <FileButton accept=".fightnight,.zip" className="btn ghost" onFiles={([f]) => openFile(f)}>Open</FileButton>
          <button type="button" className="btn ghost" data-testid="save" onClick={save}>Save</button>
          <button type="button" className="btn primary" data-testid="export-open" onClick={() => setExporting(true)}>Export</button>
        </div>
      </header>

      <nav className="side-panel">
        <div className="tabs" role="tablist">
          {(['event', 'brand', 'card', 'design'] as Tab[]).map(t => (
            <button type="button" role="tab" aria-selected={t === tab} key={t} className={t === tab ? 'on' : ''} onClick={() => setTab(t)}>{t}</button>
          ))}
        </div>
        <div className="panel-body">
          {tab === 'event' && <EventPanel {...panel} />}
          {tab === 'brand' && <BrandPanel {...panel} />}
          {tab === 'card' && <CardPanel key={p.id} {...panel} />}
          {tab === 'design' && <ThemePicker value={p.theme} onChange={theme => update(q => ({ ...q, theme }))} />}
        </div>
      </nav>

      <main>
        <div className="toolbar">
          <select aria-label="Graphic" data-testid="graphic" value={g.key} onChange={e => { setKey(e.target.value); setSelected(undefined); setPlaying(false); }}>
            {graphics.map(x => <option key={x.key} value={x.key}>{x.label}</option>)}
          </select>
          <Segmented label="Size" value={format} onChange={f => { setFormat(f); setPlaying(false); }}
            options={FORMAT_IDS.map(f => [f, { portrait: '4:5', square: '1:1', story: '9:16', wide: '16:9' }[f]])} />
          <select aria-label="Event theme" data-testid="theme" value={p.theme} onChange={e => update(q => ({ ...q, theme: e.target.value as Project['theme'] }))}>
            <option value="main-event">Main Event</option>
            <option value="underground">Underground</option>
            <option value="championship">Championship</option>
          </select>
        </div>
        <Stage p={p} g={g} format={format} assets={assets} version={version} selected={selected} transparent={transparent}
          guides={guides} playing={playing} facePick={facePick} onPlayEnd={() => setPlaying(false)} onSelect={setSelected}
          onRendered={setResult} onPatch={onPatch} onFace={onFace} />
        <div className="under">
          <label className="check"><input type="checkbox" checked={guides} onChange={e => setGuides(e.target.checked)} /> Safe area</label>
          <label className="check"><input type="checkbox" checked={transparent} onChange={e => setTransparent(e.target.checked)} /> Transparent</label>
          {(g.template === 'singles' || g.template === 'tag') && (
            <button type="button" className="btn ghost" onClick={() => { setSelected(undefined); setPlaying(v => !v); }}>{playing ? '■ Stop' : '▶ Preview motion'}</button>
          )}
          <span className="hint">Drag to move · scroll to zoom · Shift-drag moves a photo frame</span>
        </div>
      </main>

      <Inspector p={p} g={g} format={format} result={result} selected={selected} facePick={facePick} setFacePick={setFacePick}
        onSelect={id => { setSelected(id); setFacePick(false); }} update={update} onPatch={onPatch} />

      {exporting && <ExportDialog p={p} g={g} format={format} assets={assets} onClose={() => setExporting(false)} />}
      {library && (
        <div className="modal" role="dialog" aria-modal="true" aria-label="Events" onClick={e => e.target === e.currentTarget && setLibrary(undefined)}>
          <div className="sheet">
            <header><h2>Events on this computer</h2><button type="button" className="icon" aria-label="Close" onClick={() => setLibrary(undefined)}>×</button></header>
            <div className="row">
              <button type="button" className="btn primary" onClick={async () => { setLibrary(undefined); await open(newProject()); setTab('event'); }}>New event</button>
              <button type="button" className="btn" onClick={async () => { setLibrary(undefined); await open(await demoProject(assets)); }}>Load demo event</button>
            </div>
            <ul className="library">
              {library.map(x => (
                <li key={x.id}>
                  <button type="button" onClick={async () => { setLibrary(undefined); await open(x); }}>
                    <b>{x.event.title || 'Untitled'}</b><span>{x.brand.name || 'No promotion'} · {x.matches.length} {x.matches.length === 1 ? 'match' : 'matches'} · {new Date(x.updatedAt).toLocaleString()}</span>
                  </button>
                  {x.id !== p.id && <button type="button" className={doomed === x.id ? 'btn danger' : 'icon'} title="Delete event" onClick={async () => {
                    // Two presses instead of a browser dialog, which sandboxed views suppress.
                    if (doomed !== x.id) return setDoomed(x.id);
                    await store.remove('projects', x.id);
                    setLibrary(library.filter(y => y.id !== x.id));
                  }}>{doomed === x.id ? 'Delete?' : '×'}</button>}
                </li>
              ))}
            </ul>
          </div>
        </div>
      )}
      {toast && <div className="toast" role="status">{toast}</div>}
    </div>
  );
}

// Exposed for the automated end-to-end checks.
(window as unknown as { __fns: unknown }).__fns = { renderGraphic };
