import { useEffect, useRef, useState, type PointerEvent as PE } from 'react';
import { FORMATS, type FormatId, type Graphic, type LayerOverride, type Project } from '../model';
import type { AssetMap } from '../render/images';
import { MOTION } from '../render/motion';
import { renderGraphic, type RenderResult } from '../render/render';
import type { Hit } from '../render/scene';

interface Props {
  p: Project;
  g: Graphic;
  format: FormatId;
  assets: AssetMap;
  version: number; // bumps when fonts or bitmaps arrive
  selected?: string;
  transparent: boolean;
  guides: boolean;
  playing: boolean;
  facePick: boolean;
  onPlayEnd: () => void;
  onSelect: (id?: string) => void;
  onRendered: (r: RenderResult) => void;
  onPatch: (layerId: string, fn: (o: LayerOverride) => LayerOverride, gesture: string) => void;
  onFace: (hit: Hit, x: number, y: number) => void;
}

export function Stage(props: Props) {
  const { p, g, format, assets, version, selected, transparent, guides, playing, facePick } = props;
  const canvas = useRef<HTMLCanvasElement>(null);
  const wrap = useRef<HTMLDivElement>(null);
  const [hits, setHits] = useState<Hit[]>([]);
  const [size, setSize] = useState({ w: 0, h: 0 });
  const drag = useRef<{ hit: Hit; x: number; y: number; start: LayerOverride; id: string; moveSlot: boolean } | null>(null);
  const { w: W, h: H } = FORMATS[format];

  useEffect(() => {
    const el = wrap.current!;
    const ro = new ResizeObserver(() => {
      const r = el.getBoundingClientRect();
      const k = Math.min(r.width / W, r.height / H);
      setSize({ w: Math.floor(W * k), h: Math.floor(H * k) });
    });
    ro.observe(el);
    return () => ro.disconnect();
  }, [W, H]);

  useEffect(() => {
    if (playing) return;
    const raf = requestAnimationFrame(() => {
      const r = renderGraphic(canvas.current!, p, g, format, assets, { transparent });
      setHits(r.hits);
      props.onRendered(r);
    });
    return () => cancelAnimationFrame(raf);
  }, [p, g.key, g.template, format, assets, version, transparent, playing]);

  useEffect(() => {
    if (!playing) return;
    let raf = 0;
    const t0 = performance.now();
    const tick = (now: number) => {
      const t = (now - t0) / 1000;
      renderGraphic(canvas.current!, p, g, format, assets, { time: Math.min(t, MOTION.duration), transparent });
      if (t < MOTION.duration) raf = requestAnimationFrame(tick);
      else props.onPlayEnd();
    };
    raf = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(raf);
  }, [playing, p, g.key, format]);

  const toCanvas = (e: { clientX: number; clientY: number }) => {
    const r = canvas.current!.getBoundingClientRect();
    return { x: ((e.clientX - r.left) / r.width) * W, y: ((e.clientY - r.top) / r.height) * H };
  };
  const pick = (x: number, y: number) => {
    const under = [...hits].reverse().filter(h => x >= h.box.x && x <= h.box.x + h.box.w && y >= h.box.y && y <= h.box.y + h.box.h);
    return under.find(h => h.kind !== 'photo') ?? under.find(h => h.id === selected) ?? under[0];
  };
  const current = (id: string) => p.overrides[g.key]?.formats?.[format]?.[id] ?? {};

  const down = (e: PE) => {
    const { x, y } = toCanvas(e);
    if (facePick) {
      const h = [...hits].reverse().find(h => h.kind === 'photo' && h.id === selected);
      if (h) props.onFace(h, x, y);
      return;
    }
    const hit = pick(x, y);
    props.onSelect(hit?.id);
    if (!hit) return;
    (e.target as Element).setPointerCapture(e.pointerId);
    drag.current = { hit, x, y, start: current(hit.id), id: String(Date.now()), moveSlot: e.shiftKey };
  };
  const move = (e: PE) => {
    const d = drag.current;
    if (!d) return;
    const { x, y } = toCanvas(e);
    const dx = x - d.x, dy = y - d.y;
    if (Math.abs(dx) + Math.abs(dy) < 3) return;
    props.onPatch(d.hit.id, o =>
      d.hit.kind === 'photo' && !d.moveSlot
        ? { ...o, panX: (d.start.panX ?? 0) + dx / d.hit.box.w, panY: (d.start.panY ?? 0) + dy / d.hit.box.h }
        : { ...o, dx: (d.start.dx ?? 0) + dx / W, dy: (d.start.dy ?? 0) + dy / H }, d.id);
  };

  // Wheel zoom needs a non-passive listener to stop the page scrolling.
  useEffect(() => {
    const el = canvas.current!;
    const wheel = (e: WheelEvent) => {
      const hit = hits.find(h => h.id === selected);
      if (!hit) return;
      const { x, y } = toCanvas(e);
      if (x < hit.box.x || x > hit.box.x + hit.box.w || y < hit.box.y || y > hit.box.y + hit.box.h) return;
      e.preventDefault();
      const k = Math.exp(-e.deltaY * 0.0012);
      const clamp = (v: number) => Math.min(4, Math.max(0.3, v));
      props.onPatch(hit.id, o => hit.kind === 'photo' ? { ...o, zoom: clamp((o.zoom ?? 1) * k) } : { ...o, scale: clamp((o.scale ?? 1) * k) }, 'wheel' + hit.id);
    };
    el.addEventListener('wheel', wheel, { passive: false });
    return () => el.removeEventListener('wheel', wheel);
  });

  const sel = hits.find(h => h.id === selected);
  const pct = (b: Hit['box']) => ({ left: `${(b.x / W) * 100}%`, top: `${(b.y / H) * 100}%`, width: `${(b.w / W) * 100}%`, height: `${(b.h / H) * 100}%` });
  const margin = Math.min(W, H) * p.safeMargin;

  return (
    <div className="stage" ref={wrap}>
      <div className={`artboard ${transparent ? 'checker' : ''} ${facePick ? 'picking' : ''}`} style={{ width: size.w, height: size.h }}>
        <canvas ref={canvas} data-testid="preview" onPointerDown={down} onPointerMove={move}
          onPointerUp={() => (drag.current = null)} onPointerCancel={() => (drag.current = null)} />
        {guides && <div className="guide" style={pct({ x: margin, y: margin, w: W - margin * 2, h: H - margin * 2 })} />}
        {sel && !playing && <div className="selection" style={pct(sel.box)}><span>{sel.label}</span></div>}
      </div>
    </div>
  );
}
