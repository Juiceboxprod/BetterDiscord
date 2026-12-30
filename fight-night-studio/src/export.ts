import { zipSync, type Zippable } from 'fflate';
import { ArrayBufferTarget, Muxer } from 'mp4-muxer';
import { FORMATS, matchTitle, type FormatId, type Graphic, type Project, type ThemeId } from './model';
import type { AssetMap } from './render/images';
import { MOTION } from './render/motion';
import { renderGraphic } from './render/render';

export type ImageType = 'png' | 'jpg';

export const slug = (s: string, max = 48) =>
  s.normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/&/g, ' and ')
    .replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, max).replace(/-+$/, '') || 'untitled';

export const stamp = (d = new Date()) => {
  const p = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}${p(d.getMonth() + 1)}${p(d.getDate())}-${p(d.getHours())}${p(d.getMinutes())}${p(d.getSeconds())}`;
};

/** event / match / design / ratio / file */
export function exportPath(p: Project, g: Graphic, theme: ThemeId, format: FormatId, ext: string, transparent = false) {
  const event = slug(p.event.title);
  const i = p.matches.findIndex(m => m.id === g.matchId);
  const num = String(i + 1).padStart(2, '0');
  const group = i < 0 ? '00_event' : `${num}_${slug(matchTitle(p.matches[i]))}`;
  const { w, h } = FORMATS[format];
  const file = [event, i < 0 ? '00' : num, g.template, theme, `${w}x${h}`, transparent ? 'transparent' : ''].filter(Boolean).join('_');
  return `${event}/${group}/${g.template}/${theme}/${w}x${h}/${file}.${ext}`;
}

export function canvasBlob(c: HTMLCanvasElement, type: ImageType): Promise<Blob> {
  return new Promise((res, rej) =>
    c.toBlob(b => (b ? res(b) : rej(new Error('The browser could not encode the image.'))), type === 'png' ? 'image/png' : 'image/jpeg', 0.95));
}

export interface ExportJob {
  graphics: Graphic[];
  formats: FormatId[];
  types: ImageType[];
  themes?: ThemeId[]; // default: each graphic's own theme
  transparent: boolean;
}

export async function renderFiles(p: Project, assets: AssetMap, job: ExportJob, progress?: (done: number, total: number) => void) {
  const canvas = document.createElement('canvas');
  const out: { path: string; blob: Blob; warnings: string[] }[] = [];
  const used = new Set<string>();
  const total = job.graphics.reduce((n, _) => n + (job.themes?.length ?? 1), 0) * job.formats.length * job.types.length;
  for (const g of job.graphics)
    for (const themeId of job.themes ?? [undefined]) {
      const proj = themeId ? { ...p, overrides: { ...p.overrides, [g.key]: { ...p.overrides[g.key], theme: themeId } } } : p;
      for (const format of job.formats)
        for (const type of job.types) {
          // JPEG has no alpha, so it is always rendered with the background.
          const transparent = job.transparent && type === 'png';
          const r = renderGraphic(canvas, proj, g, format, assets, { transparent });
          let path = exportPath(p, g, r.theme.id, format, type, transparent);
          for (let n = 2; used.has(path); n++) path = path.replace(/(-\d+)?\.(\w+)$/, `-${n}.$2`);
          used.add(path);
          out.push({ path, blob: await canvasBlob(canvas, type), warnings: r.warnings.filter(w => w.level === 'warn').map(w => w.message) });
          progress?.(out.length, total);
          await new Promise(res => setTimeout(res));
        }
    }
  return out;
}

export async function zipFiles(files: { path: string; blob: Blob }[]): Promise<Blob> {
  const z: Zippable = {};
  for (const f of files) z[f.path] = [new Uint8Array(await f.blob.arrayBuffer()), { level: 0 }];
  return new Blob([zipSync(z) as BlobPart], { type: 'application/zip' });
}

type Saver = { save(r: { filename: string; data: Blob }): Promise<unknown> };
const host = () => (window as { claude?: { use(n: string): Promise<Saver | null> } }).claude;

export async function download(blob: Blob, name: string) {
  // A hosted preview runs in a sandbox that only allows saves through its own API,
  // which also has no ".fightnight" type, so project files travel as .zip there.
  const saver = await host()?.use('downloads');
  if (saver) {
    try { await saver.save({ filename: name.replace(/\.fightnight$/, '.fightnight.zip'), data: blob }); }
    catch (e) {
      const code = (e as { code?: string }).code;
      throw new Error(code === 'declined' ? 'Save cancelled.' : `This preview could not save the file (${code ?? 'unknown'}). Use the downloaded app instead.`);
    }
    return;
  }
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = name;
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(a.href), 30_000);
}

// ── Motion ────────────────────────────────────────────────────────────────

async function h264Config(w: number, h: number): Promise<VideoEncoderConfig> {
  if (typeof VideoEncoder !== 'undefined')
    for (const codec of ['avc1.640028', 'avc1.4d0028', 'avc1.640032']) {
      const c: VideoEncoderConfig = { codec, width: w, height: h, bitrate: 12_000_000, framerate: MOTION.fps, avc: { format: 'avc' } };
      if ((await VideoEncoder.isConfigSupported(c)).supported) return c;
    }
  throw new Error('This browser cannot encode H.264. Use current Chrome or Safari, or export the PNG sequence instead.');
}

/** Silent H.264 MP4 rendered frame by frame from the same renderer as the stills. */
export async function renderMp4(p: Project, g: Graphic, format: FormatId, assets: AssetMap, progress?: (d: number, t: number) => void) {
  const { w, h } = FORMATS[format];
  const config = await h264Config(w, h);
  const muxer = new Muxer({ target: new ArrayBufferTarget(), video: { codec: 'avc', width: w, height: h, frameRate: MOTION.fps }, fastStart: 'in-memory' });
  let failure: Error | undefined;
  const enc = new VideoEncoder({ output: (c, m) => muxer.addVideoChunk(c, m), error: e => (failure = e) });
  enc.configure(config);
  const canvas = document.createElement('canvas');
  const frames = MOTION.duration * MOTION.fps;
  for (let i = 0; i < frames; i++) {
    if (failure) throw failure;
    renderGraphic(canvas, p, g, format, assets, { time: i / MOTION.fps });
    const frame = new VideoFrame(canvas, { timestamp: (i * 1e6) / MOTION.fps, duration: 1e6 / MOTION.fps });
    enc.encode(frame, { keyFrame: i % (MOTION.fps * 2) === 0 });
    frame.close();
    while (enc.encodeQueueSize > 4) await new Promise(res => setTimeout(res, 4));
    if (i % 3 === 0) { progress?.(i + 1, frames); await new Promise(res => setTimeout(res)); }
  }
  await enc.flush();
  enc.close();
  if (failure) throw failure;
  muxer.finalize();
  return new Blob([muxer.target.buffer], { type: 'video/mp4' });
}

/** Alpha-preserving image sequence that Premiere and After Effects import directly. */
export async function renderSequence(p: Project, g: Graphic, format: FormatId, assets: AssetMap, progress?: (d: number, t: number) => void) {
  const canvas = document.createElement('canvas');
  const frames = MOTION.duration * MOTION.fps;
  const files: { path: string; blob: Blob }[] = [];
  const base = slug(p.event.title) + '_motion';
  for (let i = 0; i < frames; i++) {
    renderGraphic(canvas, p, g, format, assets, { time: i / MOTION.fps, transparent: true });
    files.push({ path: `${base}/frame_${String(i).padStart(4, '0')}.png`, blob: await canvasBlob(canvas, 'png') });
    progress?.(i + 1, frames);
  }
  return zipFiles(files);
}
