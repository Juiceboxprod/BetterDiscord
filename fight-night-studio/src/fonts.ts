// Bundled fonts are all SIL Open Font License 1.1 (see LICENSES.md).
import '@fontsource/anton/latin-400.css';
import '@fontsource/anton/latin-ext-400.css';
import '@fontsource/barlow-condensed/latin-600.css';
import '@fontsource/barlow-condensed/latin-ext-600.css';
import '@fontsource/barlow-condensed/latin-800-italic.css';
import '@fontsource/oswald/latin-700.css';
import '@fontsource/oswald/latin-ext-700.css';
import '@fontsource/space-mono/latin-700.css';
import '@fontsource/cinzel/latin-700.css';
import '@fontsource/cinzel/latin-ext-700.css';
import '@fontsource/cormorant-garamond/latin-600-italic.css';
import '@fontsource/inter/latin-400.css';
import '@fontsource/inter/latin-500.css';
import '@fontsource/inter/latin-600.css';
import '@fontsource/inter/latin-ext-500.css';
import { all, put } from './store';
import { THEMES } from './render/themes';

export interface UserFont { family: string; blob: Blob }

async function register(f: UserFont) {
  const face = new FontFace(f.family, await f.blob.arrayBuffer());
  await face.load();
  document.fonts.add(face);
}
export async function installFont(file: File): Promise<string> {
  const family = file.name.replace(/\.(ttf|otf|woff2?)$/i, '').replace(/[^\w \-]/g, ' ').trim() || 'User Font';
  const f = { family, blob: file as Blob };
  try { await register(f); }
  catch { throw new Error('That font file could not be loaded. Use TTF, OTF or WOFF2.'); }
  await put('fonts', family, f);
  return family;
}
export async function loadFonts(): Promise<string[]> {
  const specs = Object.values(THEMES).flatMap(t => [t.display, t.accentFont, t.meta]);
  await Promise.all(specs.map(f => document.fonts.load(`${f.style ?? 'normal'} ${f.weight} 40px "${f.family}"`)));
  const names: string[] = [];
  const brand = window.__STUDIO_BRAND__;
  if (brand?.font) {
    await register({ family: brand.font.family, blob: new Blob([Uint8Array.from(atob(brand.font.data.split(',')[1]), c => c.charCodeAt(0))]) }).catch(() => {});
    names.push(brand.font.family);
  }
  for (const f of await all<UserFont>('fonts')) {
    await register(f).then(() => names.push(f.family)).catch(() => {});
  }
  return [...new Set(names)];
}

declare global {
  interface Window {
    /** Injected only into Logan's private build. Never present in the distributable. */
    __STUDIO_BRAND__?: { logo?: string; font?: { family: string; data: string } };
  }
}
