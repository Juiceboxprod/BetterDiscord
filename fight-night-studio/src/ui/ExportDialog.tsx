import { useState } from 'react';
import { download, renderFiles, renderMp4, renderSequence, slug, stamp, zipFiles, exportPath, type ImageType } from '../export';
import { FORMATS, FORMAT_IDS, listGraphics, type FormatId, type Graphic, type Project, type ThemeId } from '../model';
import type { AssetMap } from '../render/images';
import { MOTION } from '../render/motion';
import { graphicTheme } from '../render/render';
import { THEMES } from '../render/themes';
import { Segmented } from './common';

type Scope = 'graphic' | 'match' | 'event';

export function ExportDialog({ p, g, format, assets, onClose }: { p: Project; g: Graphic; format: FormatId; assets: AssetMap; onClose: () => void }) {
  const [scope, setScope] = useState<Scope>('graphic');
  const [formats, setFormats] = useState<FormatId[]>([format]);
  const [png, setPng] = useState(true);
  const [jpg, setJpg] = useState(false);
  const [allThemes, setAllThemes] = useState(false);
  const [transparent, setTransparent] = useState(false);
  const [busy, setBusy] = useState('');
  const [done, setDone] = useState<{ note: string; issues: string[] }>();
  const [error, setError] = useState('');

  const graphics = listGraphics(p).filter(x => scope === 'event' || (scope === 'graphic' ? x.key === g.key : g.matchId ? x.matchId === g.matchId : x.key === g.key));
  const types = [png && 'png', jpg && 'jpg'].filter(Boolean) as ImageType[];
  const themes = allThemes ? (Object.keys(THEMES) as ThemeId[]) : undefined;
  const count = graphics.length * formats.length * types.length * (themes?.length ?? 1);
  const animatable = g.template === 'singles' || g.template === 'tag';

  async function run(fn: () => Promise<{ note: string; issues: string[] }>) {
    setError(''); setDone(undefined); setBusy('Rendering…');
    try { setDone(await fn()); }
    catch (e) { setError(e instanceof Error ? e.message : String(e)); }
    setBusy('');
  }
  const progress = (d: number, t: number) => setBusy(`Rendering ${d} of ${t}…`);

  const stills = () => run(async () => {
    const files = await renderFiles(p, assets, { graphics, formats, types, themes, transparent }, progress);
    const issues = [...new Set(files.flatMap(f => f.warnings.map(w => `${f.path.split('/').pop()}: ${w}`)))];
    if (files.length === 1) {
      const name = files[0].path.split('/').pop()!.replace(/\.(\w+)$/, `_${stamp()}.$1`);
      await download(files[0].blob, name);
      return { note: `Saved ${name}`, issues };
    }
    const name = `${slug(p.event.title)}_graphics_${stamp()}.zip`;
    await download(await zipFiles(files), name);
    return { note: `Saved ${name} (${files.length} files)`, issues };
  });
  const video = () => run(async () => {
    const theme = graphicTheme(p, g).id;
    const blob = await renderMp4(p, g, format, assets, progress);
    const name = exportPath(p, g, theme, format, 'mp4').split('/').pop()!.replace('.mp4', `_${stamp()}.mp4`);
    await download(blob, name);
    return { note: `Saved ${name}`, issues: [] };
  });
  const sequence = () => run(async () => {
    const blob = await renderSequence(p, g, format, assets, progress);
    const name = `${slug(p.event.title)}_alpha-sequence_${stamp()}.zip`;
    await download(blob, name);
    return { note: `Saved ${name}`, issues: [] };
  });

  return (
    <div className="modal" role="dialog" aria-modal="true" aria-label="Export" onClick={e => e.target === e.currentTarget && !busy && onClose()}>
      <div className="sheet">
        <header><h2>Export</h2><button type="button" className="icon" aria-label="Close" disabled={!!busy} onClick={onClose}>×</button></header>
        <Segmented label="Scope" value={scope} onChange={setScope} options={[['graphic', 'This graphic'], ['match', 'This match'], ['event', 'Whole event']]} />
        <div className="checks">
          {FORMAT_IDS.map(f => (
            <label key={f} className="check">
              <input type="checkbox" checked={formats.includes(f)} onChange={e => setFormats(e.target.checked ? [...formats, f] : formats.filter(x => x !== f))} />
              {FORMATS[f].label}<small>{FORMATS[f].w}×{FORMATS[f].h}</small>
            </label>
          ))}
        </div>
        <div className="row wrap">
          <label className="check"><input type="checkbox" checked={png} onChange={e => setPng(e.target.checked)} /> PNG</label>
          <label className="check"><input type="checkbox" checked={jpg} onChange={e => setJpg(e.target.checked)} /> JPEG (95%)</label>
          <label className="check"><input type="checkbox" checked={transparent} onChange={e => setTransparent(e.target.checked)} /> Transparent PNG</label>
          <label className="check"><input type="checkbox" checked={allThemes} onChange={e => setAllThemes(e.target.checked)} /> All three themes</label>
        </div>
        <button type="button" className="btn primary" data-testid="export-run" disabled={!!busy || !count} onClick={stills}>
          Export {count} {count === 1 ? 'file' : 'files'}
        </button>
        {animatable && (
          <div className="motion-box">
            <h3>Animated announcement</h3>
            <p className="hint">{MOTION.duration}s silent, {FORMATS[format].w}×{FORMATS[format].h}, {MOTION.fps} fps. Uses the size you are previewing.</p>
            <div className="row">
              <button type="button" className="btn" data-testid="export-mp4" disabled={!!busy} onClick={video}>H.264 MP4</button>
              <button type="button" className="btn ghost" disabled={!!busy} onClick={sequence}>Transparent PNG sequence</button>
            </div>
          </div>
        )}
        {busy && <p className="busy">{busy}</p>}
        {error && <p className="error" role="alert">{error}</p>}
        {done && (
          <div className="done" data-testid="export-done">
            <p>{done.note}</p>
            {done.issues.length > 0 && <details><summary>{done.issues.length} layout notes to check</summary><ul>{done.issues.map(i => <li key={i}>{i}</li>)}</ul></details>}
          </div>
        )}
      </div>
    </div>
  );
}
