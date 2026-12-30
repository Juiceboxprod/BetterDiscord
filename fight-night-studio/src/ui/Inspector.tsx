import type { FormatId, Graphic, LayerOverride, Project, ThemeId } from '../model';
import type { RenderResult } from '../render/render';
import { THEMES } from '../render/themes';
import { Segmented, Slider } from './common';

interface Props {
  p: Project;
  g: Graphic;
  format: FormatId;
  result?: RenderResult;
  selected?: string;
  facePick: boolean;
  setFacePick: (v: boolean) => void;
  onSelect: (id?: string) => void;
  update: (fn: (p: Project) => Project, gesture?: string) => void;
  onPatch: (layerId: string, fn: (o: LayerOverride) => LayerOverride, gesture: string) => void;
}

export function Inspector({ p, g, format, result, selected, facePick, setFacePick, onSelect, update, onPatch }: Props) {
  const go = p.overrides[g.key] ?? {};
  const sel = result?.hits.find(h => h.id === selected);
  const o = (selected && go.formats?.[format]?.[selected]) || {};
  const patch = (v: Partial<LayerOverride>, k: string) => onPatch(selected!, x => ({ ...x, ...v }), `ins-${k}-${selected}`);
  const setGraphic = (fn: (x: NonNullable<typeof go>) => typeof go, gesture?: string) =>
    update(q => ({ ...q, overrides: { ...q.overrides, [g.key]: fn(q.overrides[g.key] ?? {}) } }), gesture);
  const hidden = Object.entries(go.formats?.[format] ?? {}).filter(([, v]) => v.hidden).map(([k]) => k);
  const hasEdits = !!(go.text || go.color || go.formats?.[format]);

  return (
    <aside className="inspector">
      <section>
        <h3>This graphic</h3>
        <label className="field">
          <span>Theme override</span>
          <select value={go.theme ?? ''} onChange={e => setGraphic(x => ({ ...x, theme: (e.target.value || undefined) as ThemeId | undefined }))}>
            <option value="">Follow event ({THEMES[p.theme].name})</option>
            {Object.values(THEMES).map(t => <option key={t.id} value={t.id}>{t.name}</option>)}
          </select>
        </label>
        <button type="button" className="btn ghost" disabled={!hasEdits}
          onClick={() => { onSelect(undefined); setGraphic(x => { const formats = { ...x.formats }; delete formats[format]; return { theme: x.theme, formats }; }); }}>
          Reset this layout
        </button>
      </section>

      <section>
        <h3>{sel ? sel.label : 'Layer'}</h3>
        <select aria-label="Select layer" value={selected ?? ''} onChange={e => onSelect(e.target.value || undefined)}>
          <option value="">Click the artwork or choose…</option>
          {result?.hits.map(h => <option key={h.id} value={h.id}>{h.label}</option>)}
        </select>
        {sel?.kind === 'text' && (
          <>
            <label className="field">
              <span>Text override</span>
              <input value={go.text?.[sel.id] ?? ''} placeholder="From event data"
                onChange={e => setGraphic(x => { const text = { ...x.text }; if (e.target.value) text[sel.id] = e.target.value; else delete text[sel.id]; return { ...x, text }; }, 'text' + sel.id)} />
            </label>
            <div className="row">
              <label className="color"><input type="color" value={go.color?.[sel.id] ?? p.brand.text}
                onChange={e => setGraphic(x => ({ ...x, color: { ...x.color, [sel.id]: e.target.value } }), 'color' + sel.id)} /> Colour</label>
              {go.color?.[sel.id] && <button type="button" className="btn ghost" onClick={() => setGraphic(x => { const color = { ...x.color }; delete color[sel.id]; return { ...x, color }; })}>Theme colour</button>}
            </div>
          </>
        )}
        {sel && sel.kind !== 'photo' && (
          <Segmented label="Alignment" value={o.align ?? ('' as 'left')} options={[['left', 'Left'], ['center', 'Center'], ['right', 'Right']]} onChange={v => patch({ align: v }, 'align')} />
        )}
        {sel?.kind === 'photo' && (
          <>
            <Slider label="Photo zoom" min={0.3} max={3} step={0.01} value={o.zoom ?? 1} onChange={v => patch({ zoom: v }, 'zoom')} />
            <Slider label="Photo left / right" min={-1} max={1} step={0.005} value={o.panX ?? 0} onChange={v => patch({ panX: v }, 'panx')} />
            <Slider label="Photo up / down" min={-1} max={1} step={0.005} value={o.panY ?? 0} onChange={v => patch({ panY: v }, 'pany')} />
            <div className="row">
              <button type="button" className={`btn ${facePick ? '' : 'ghost'}`} onClick={() => setFacePick(!facePick)}>{facePick ? 'Click the face…' : 'Set face point'}</button>
              <label className="check"><input type="checkbox" checked={!!o.flip} onChange={e => patch({ flip: e.target.checked }, 'flip')} /> Mirror</label>
            </div>
          </>
        )}
        {sel && (
          <>
            <Slider label={sel.kind === 'photo' ? 'Frame size' : 'Size'} min={0.4} max={2} step={0.01} value={o.scale ?? 1} onChange={v => patch({ scale: v }, 'scale')} />
            <Slider label="Move horizontal" min={-0.5} max={0.5} step={0.002} value={o.dx ?? 0} onChange={v => patch({ dx: v }, 'dx')} format={v => `${(v * 100).toFixed(1)}%`} />
            <Slider label="Move vertical" min={-0.5} max={0.5} step={0.002} value={o.dy ?? 0} onChange={v => patch({ dy: v }, 'dy')} format={v => `${(v * 100).toFixed(1)}%`} />
            <div className="row">
              <button type="button" className="btn ghost" onClick={() => onPatch(sel.id, () => ({}), 'reset')}>Reset layer</button>
              <button type="button" className="btn ghost" onClick={() => { patch({ hidden: true }, 'hide'); onSelect(undefined); }}>Hide</button>
            </div>
          </>
        )}
        {hidden.length > 0 && (
          <div className="hidden-layers">
            {hidden.map(id => <button type="button" key={id} className="btn ghost" onClick={() => onPatch(id, x => ({ ...x, hidden: false }), 'show')}>Show {id}</button>)}
          </div>
        )}
      </section>

      <section>
        <h3>Checks</h3>
        {result?.warnings.length ? (
          <ul className="warnings">
            {result.warnings.map((w, i) => (
              <li key={i} className={w.level}><button type="button" onClick={() => w.layerId && onSelect(w.layerId)}>{w.message}</button></li>
            ))}
          </ul>
        ) : <p className="ok">Layout looks good in this size.</p>}
      </section>
    </aside>
  );
}
