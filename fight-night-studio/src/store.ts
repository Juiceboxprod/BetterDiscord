import { strFromU8, strToU8, unzipSync, zipSync, type Zippable } from 'fflate';
import { uid, type AssetMeta, type Project } from './model';
import type { AssetMap } from './render/images';

export interface AssetRecord { meta: AssetMeta; blob: Blob }
type Store = 'projects' | 'assets' | 'fonts';

const memory: Record<Store, Map<string, unknown>> = { projects: new Map(), assets: new Map(), fonts: new Map() };
export let persistent = true;

let dbPromise: Promise<IDBDatabase | null> | undefined;
function db() {
  return (dbPromise ??= new Promise(resolve => {
    const fail = () => { persistent = false; resolve(null); };
    try {
      const req = indexedDB.open('fight-night-studio', 1);
      req.onupgradeneeded = () => {
        for (const s of ['projects', 'assets', 'fonts']) req.result.createObjectStore(s);
      };
      req.onsuccess = () => resolve(req.result);
      req.onerror = fail;
    } catch { fail(); }
  }));
}
function tx<T>(store: Store, mode: IDBTransactionMode, fn: (s: IDBObjectStore) => IDBRequest<T>): Promise<T | null> {
  return db().then(d => d && new Promise<T>((res, rej) => {
    const t = d.transaction(store, mode);
    const r = fn(t.objectStore(store));
    t.oncomplete = () => res(r.result);
    t.onerror = () => rej(t.error);
  }));
}
export async function put(store: Store, key: string, value: unknown) {
  memory[store].set(key, value);
  await tx(store, 'readwrite', s => s.put(value, key));
}
export async function get<T>(store: Store, key: string): Promise<T | undefined> {
  return ((await tx(store, 'readonly', s => s.get(key))) ?? memory[store].get(key)) as T | undefined;
}
export async function all<T>(store: Store): Promise<T[]> {
  return ((await tx(store, 'readonly', s => s.getAll())) ?? [...memory[store].values()]) as T[];
}
export async function remove(store: Store, key: string) {
  memory[store].delete(key);
  await tx(store, 'readwrite', s => s.delete(key));
}

// ── Images ────────────────────────────────────────────────────────────────

export async function decode(blob: Blob): Promise<ImageBitmap> {
  if (!blob.type.includes('svg')) return createImageBitmap(blob, { imageOrientation: 'from-image' });
  const url = URL.createObjectURL(blob);
  try {
    const img = new Image();
    img.src = url;
    await img.decode();
    const k = 2000 / Math.max(img.naturalWidth || 1, img.naturalHeight || 1);
    const c = document.createElement('canvas');
    c.width = Math.max(1, Math.round((img.naturalWidth || 1) * k));
    c.height = Math.max(1, Math.round((img.naturalHeight || 1) * k));
    c.getContext('2d')!.drawImage(img, 0, 0, c.width, c.height);
    return createImageBitmap(c);
  } finally { URL.revokeObjectURL(url); }
}

/** Finds transparency, subject bounds and a starting face point. */
export function analyse(bitmap: ImageBitmap): Pick<AssetMeta, 'hasAlpha' | 'bbox' | 'focal'> {
  const k = Math.min(1, 320 / Math.max(bitmap.width, bitmap.height));
  const w = Math.max(1, Math.round(bitmap.width * k)), h = Math.max(1, Math.round(bitmap.height * k));
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  const g = c.getContext('2d', { willReadFrequently: true })!;
  g.drawImage(bitmap, 0, 0, w, h);
  const d = g.getImageData(0, 0, w, h).data;
  let x0 = w, y0 = h, x1 = -1, y1 = -1, clear = 0;
  for (let y = 0; y < h; y++)
    for (let x = 0; x < w; x++) {
      const a = d[(y * w + x) * 4 + 3];
      if (a < 250) clear++;
      if (a > 24) { x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
    }
  const hasAlpha = clear > w * h * 0.02 && x1 >= 0;
  if (!hasAlpha) return { hasAlpha, bbox: { x: 0, y: 0, w: 1, h: 1 }, focal: { x: 0.5, y: 0.26 } };
  const bh = y1 - y0 + 1;
  // Face estimate: centre of mass of the top slice of the subject.
  let sum = 0, n = 0;
  for (let y = y0; y < y0 + bh * 0.14; y++)
    for (let x = x0; x <= x1; x++) if (d[(y * w + x) * 4 + 3] > 24) { sum += x; n++; }
  return {
    hasAlpha,
    bbox: { x: x0 / w, y: y0 / h, w: (x1 - x0 + 1) / w, h: bh / h },
    focal: { x: n ? sum / n / w : (x0 + x1) / 2 / w, y: (y0 + bh * 0.13) / h },
  };
}

export async function importImage(blob: Blob, name: string, assets: AssetMap): Promise<AssetMeta> {
  let bitmap: ImageBitmap;
  try { bitmap = await decode(blob); }
  catch { throw new Error(`"${name}" could not be read. Use PNG, JPEG, WebP or SVG (export HEIC as JPEG first).`); }
  const meta: AssetMeta = {
    id: uid(), name, mime: blob.type || 'image/png', width: bitmap.width, height: bitmap.height, ...analyse(bitmap),
  };
  assets.set(meta.id, { meta, bitmap });
  await put('assets', meta.id, { meta, blob } satisfies AssetRecord);
  return meta;
}

export function assetIds(p: Project): string[] {
  const ids = p.matches.flatMap(m => m.sides.flatMap(s => s.wrestlers.map(w => w.assetId)));
  return [...new Set([p.brand.logoAssetId, ...ids].filter((x): x is string => !!x))];
}
export async function loadAssets(p: Project, assets: AssetMap) {
  for (const id of assetIds(p)) {
    if (assets.has(id)) continue;
    const rec = await get<AssetRecord>('assets', id);
    if (rec) assets.set(id, { meta: rec.meta, bitmap: await decode(rec.blob) });
  }
}

// ── Portable project files ────────────────────────────────────────────────

const EXT: Record<string, string> = { 'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp', 'image/svg+xml': 'svg' };

/** A zip holding project.json plus the untouched original uploads. */
export async function packProject(p: Project): Promise<Blob> {
  const files: Zippable = {};
  const metas: (AssetMeta & { file: string })[] = [];
  for (const id of assetIds(p)) {
    const rec = await get<AssetRecord>('assets', id);
    if (!rec) continue;
    const file = `assets/${id}.${EXT[rec.meta.mime] ?? 'bin'}`;
    files[file] = [new Uint8Array(await rec.blob.arrayBuffer()), { level: 0 }];
    metas.push({ ...rec.meta, file });
  }
  files['project.json'] = strToU8(JSON.stringify(p, null, 2));
  files['assets.json'] = strToU8(JSON.stringify(metas, null, 2));
  return new Blob([zipSync(files) as BlobPart], { type: 'application/zip' });
}

export async function unpackProject(file: Blob): Promise<Project> {
  let z: Record<string, Uint8Array>;
  try { z = unzipSync(new Uint8Array(await file.arrayBuffer())); }
  catch { throw new Error('That is not a Fight Night project file.'); }
  if (!z['project.json']) throw new Error('That is not a Fight Night project file.');
  const p = JSON.parse(strFromU8(z['project.json'])) as Project;
  if (p.schema !== 1) throw new Error('This project was made by a newer version of the studio.');
  for (const m of JSON.parse(strFromU8(z['assets.json'] ?? strToU8('[]'))) as (AssetMeta & { file: string })[]) {
    const { file: path, ...meta } = m;
    const bytes = z[path];
    if (bytes && !(await get('assets', meta.id)))
      await put('assets', meta.id, { meta, blob: new Blob([bytes as BlobPart], { type: meta.mime }) });
  }
  // Never overwrite a project already in the library.
  if (await get('projects', p.id)) {
    const existing = await get<Project>('projects', p.id);
    if (existing && existing.updatedAt !== p.updatedAt) p.id = uid();
  }
  await put('projects', p.id, p);
  return p;
}
