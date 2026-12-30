// Drives the built app like a user. Run `npm run build` first.
// Needs a Playwright Chromium (`npx playwright install chromium`) and ffprobe for the video check.
import { chromium } from 'playwright';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import { mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import { unzipSync, strFromU8 } from 'fflate';

const OUT = resolve('e2e-output');
rmSync(OUT, { recursive: true, force: true });
mkdirSync(OUT, { recursive: true });
const APP = pathToFileURL(resolve('release/FightNightStudio.html')).href;
const results = [];
const check = (name, ok, extra = '') => { results.push([ok, name, extra]); console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${extra ? '  — ' + extra : ''}`); };
const sha = b => createHash('sha256').update(b).digest('hex');
const pngSize = b => [b.readUInt32BE(16), b.readUInt32BE(20)];
const jpgSize = b => { for (let i = 2; i < b.length;) { const m = b[i + 1], len = b.readUInt16BE(i + 2); if (m >= 0xc0 && m <= 0xc3) return [b.readUInt16BE(i + 7), b.readUInt16BE(i + 5)]; i += 2 + len; } };

const browser = await chromium.launch();
const errors = [];
async function openApp(viewport = { width: 1440, height: 900 }) {
  const ctx = await browser.newContext({ viewport, acceptDownloads: true });
  const page = await ctx.newPage();
  page.on('pageerror', e => errors.push(e.message));
  page.on('console', m => m.type() === 'error' && errors.push(m.text()));
  await page.goto(APP);
  await page.waitForSelector('[data-testid=preview]');
  await page.waitForTimeout(600);
  return page;
}
async function grab(page, click, name) {
  const [d] = await Promise.all([page.waitForEvent('download', { timeout: 600_000 }), click()]);
  const path = `${OUT}/${name}`;
  await d.saveAs(path);
  return readFileSync(path);
}
const settle = p => p.waitForTimeout(350);
const warnings = async p => (await p.locator('.warnings li').allInnerTexts()).join(' | ');
const graphic = async (p, label) => { await p.selectOption('[data-testid=graphic]', { label }); await settle(p); };
const size = async (p, s) => { await p.getByRole('group', { name: 'Size' }).getByRole('button', { name: s, exact: true }).click(); await settle(p); };
async function exportCurrent(page, name, opts = {}) {
  await page.click('[data-testid=export-open]');
  if (opts.transparent) await page.getByRole('dialog').getByLabel('Transparent PNG').check();
  const buf = await grab(page, () => page.click('[data-testid=export-run]'), name);
  await page.getByRole('button', { name: 'Close' }).click();
  return buf;
}
/** Alpha of the four corners and the fraction of opaque pixels. */
const alphaInfo = (page, buf) => page.evaluate(async b64 => {
  const bmp = await createImageBitmap(await (await fetch('data:image/png;base64,' + b64)).blob());
  const c = new OffscreenCanvas(bmp.width, bmp.height), g = c.getContext('2d');
  g.drawImage(bmp, 0, 0);
  const d = g.getImageData(0, 0, bmp.width, bmp.height).data;
  const a = (x, y) => d[(y * bmp.width + x) * 4 + 3];
  let solid = 0; for (let i = 3; i < d.length; i += 4) if (d[i] > 250) solid++;
  return { corners: [a(0, 0), a(bmp.width - 1, 0), a(0, bmp.height - 1), a(bmp.width - 1, bmp.height - 1)], solid: solid / (bmp.width * bmp.height) };
}, buf.toString('base64'));

// ── Fixtures: shapes only, generated on the fly ──
let page = await openApp();
const make = (w, h, type, faceX, cut) => page.evaluate(([w, h, type, faceX, cut]) => {
  const c = document.createElement('canvas'); c.width = w; c.height = h;
  const g = c.getContext('2d');
  if (!cut) { const bg = g.createLinearGradient(0, 0, w, h); bg.addColorStop(0, '#7a8a99'); bg.addColorStop(1, '#22282f'); g.fillStyle = bg; g.fillRect(0, 0, w, h); }
  const r = Math.min(w, h) * 0.11, x = w * faceX, y = h * 0.24;
  g.fillStyle = '#d9d2c4'; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill();
  g.fillStyle = '#c2412d'; g.fillRect(x - r * 1.8, y + r * 1.2, r * 3.6, h);
  g.fillStyle = '#111'; g.fillRect(x - r * 0.5, y - r * 0.2, r, r * 0.18);
  return c.toDataURL(type, 0.9).split(',')[1];
}, [w, h, type, faceX, cut]).then(b => Buffer.from(b, 'base64'));
const fx = {
  landscape: { name: 'landscape.jpg', mimeType: 'image/jpeg', buffer: await make(3000, 2000, 'image/jpeg', 0.78, false) },
  portrait: { name: 'portrait.jpg', mimeType: 'image/jpeg', buffer: await make(1400, 2100, 'image/jpeg', 0.5, false) },
  cutout: { name: 'cutout.png', mimeType: 'image/png', buffer: await make(1100, 2200, 'image/png', 0.5, true) },
  lowres: { name: 'lowres.jpg', mimeType: 'image/jpeg', buffer: await make(240, 320, 'image/jpeg', 0.5, false) },
};

check('demo event loads with 3 matches', (await page.locator('.match').count()) === 3);
const opener = 'Match 1 · June Harlow vs Mara Voss';
await graphic(page, opener);
await page.locator('.match-head').first().click();
if (!(await page.locator('.wrestler').count())) await page.locator('.match-head').first().click();
const upload = async (i, f) => {
  const [chooser] = await Promise.all([page.waitForEvent('filechooser'), page.locator('.thumb').nth(i).click()]);
  await chooser.setFiles(f); await page.waitForTimeout(700);
};

// Landscape + portrait sources, then set the face point on the off-centre one.
await upload(0, fx.landscape); await upload(1, fx.portrait);
writeFileSync(`${OUT}/upload_landscape_portrait.png`, await exportCurrent(page, 'tmp.png'));
await page.getByLabel('Select layer').selectOption('photo-0-0');
await page.getByRole('button', { name: 'Set face point' }).click();
const box = await page.locator('[data-testid=preview]').boundingBox();
const before = await exportCurrent(page, 'face_before.png');
await page.getByRole('button', { name: 'Click the face…' }).count();
await page.mouse.click(box.x + box.width * 0.45, box.y + box.height * 0.27);
await settle(page);
check('face point re-frames a landscape photo', sha(before) !== sha(await exportCurrent(page, 'face_after.png')));

await upload(0, fx.cutout); await upload(1, fx.lowres);
check('low-resolution source raises a warning', /low resolution/.test(await warnings(page)), await warnings(page));
writeFileSync(`${OUT}/upload_cutout_lowres.png`, await exportCurrent(page, 'tmp.png'));
await upload(1, fx.portrait);

// Long and short names.
const names = page.getByLabel('Wrestler name');
await names.nth(0).fill('Bartholomew Montgomery-Kingsley the Third');
await names.nth(1).fill('Bo');
await page.waitForTimeout(500);
const long = 'Match 1 · Bartholomew Montgomery-Kingsley the Third vs Bo';
for (const s of ['4:5', '1:1', '9:16', '16:9']) {
  await size(page, s);
  const w = await warnings(page);
  check(`long name fits inside safe area at ${s}`, !/safe margin|covers/.test(w), w);
  await exportCurrent(page, `longname_${s.replace(':', 'x')}.png`);
}
await size(page, '4:5');

// Manual edits and undo.
const a = await exportCurrent(page, 'edit_a.png');
await page.getByLabel('Select layer').selectOption('name-0');
await page.getByLabel('Text override').fill('The Baron');
await settle(page);
const b = await exportCurrent(page, 'edit_b.png');
check('text override changes the export', sha(a) !== sha(b));
await page.getByRole('button', { name: 'Undo' }).click(); await settle(page);
check('undo restores the previous artwork exactly', sha(a) === sha(await exportCurrent(page, 'edit_undo.png')));
await page.getByLabel('Select layer').selectOption('');
const bx = await page.locator('[data-testid=preview]').boundingBox();
await page.mouse.move(bx.x + bx.width * 0.2, bx.y + bx.height * 0.3); await page.mouse.down();
await page.mouse.move(bx.x + bx.width * 0.3, bx.y + bx.height * 0.34, { steps: 6 }); await page.mouse.up(); await settle(page);
check('dragging a portrait re-positions it', sha(a) !== sha(await exportCurrent(page, 'drag.png')));
check('transparent PNG has clear background', await (async () => {
  const t = await exportCurrent(page, 'transparent.png', { transparent: true });
  const i = await alphaInfo(page, t);
  return i.corners.every(v => v === 0) && i.solid < 0.7;
})());

// Brand colours and themes.
await page.getByRole('tab', { name: 'brand' }).click();
const colors = page.locator('.swatches input');
await colors.nth(0).fill('#ffd400'); await colors.nth(1).fill('#12a150');
await settle(page);
for (const t of ['main-event', 'underground', 'championship']) {
  await page.selectOption('[data-testid=theme]', t); await settle(page);
  writeFileSync(`${OUT}/colours_${t}.png`, await exportCurrent(page, 'tmp.png'));
}
await colors.nth(3).fill('#101010'); await settle(page);
check('low-contrast text colour raises a warning', /low contrast/.test(await warnings(page)));
await colors.nth(3).fill('#f5f5f2');
await page.selectOption('[data-testid=theme]', 'underground'); await settle(page);

// Save, then reopen in a brand-new browser profile.
const project = await grab(page, () => page.click('[data-testid=save]'), 'project.fightnight');
const zip = unzipSync(new Uint8Array(project));
const stored = Object.entries(zip).filter(([k]) => k.startsWith('assets/')).map(([, v]) => sha(v));
check('project file keeps original uploads byte-for-byte', [fx.cutout, fx.portrait].every(f => stored.includes(sha(f.buffer))));
check('project file holds no fonts', !Object.keys(zip).some(k => /\.(ttf|otf|woff2?)$/.test(k)));
const current = await exportCurrent(page, 'before_reopen.png');
const fresh = await openApp();
const [chooser] = await Promise.all([fresh.waitForEvent('filechooser'), fresh.getByRole('button', { name: 'Open', exact: true }).click()]);
await chooser.setFiles(`${OUT}/project.fightnight`);
await fresh.waitForTimeout(1500);
await graphic(fresh, long);
check('reopened project renders pixel-identical', sha(current) === sha(await exportCurrent(fresh, 'after_reopen.png')));
check('project.json is readable', JSON.parse(strFromU8(zip['project.json'])).matches.length === 3);

// Batch: whole event, every size, PNG and JPEG.
await page.click('[data-testid=export-open]');
const dlg = page.getByRole('dialog');
await dlg.getByRole('button', { name: 'Whole event' }).click();
for (const n of ['Square', 'Story', 'Broadcast']) await dlg.getByLabel(n).check();
await dlg.getByLabel('JPEG').check();
const batch = unzipSync(new Uint8Array(await grab(page, () => page.click('[data-testid=export-run]'), 'batch.zip')));
await page.getByRole('button', { name: 'Close' }).click();
const paths = Object.keys(batch);
check('batch export has 6 graphics × 4 sizes × 2 types', paths.length === 48, `${paths.length} files`);
check('every batch image matches the size in its folder', paths.every(p => {
  const [w, h] = p.match(/\/(\d+)x(\d+)\//).slice(1).map(Number);
  const buf = Buffer.from(batch[p]);
  const got = p.endsWith('.png') ? pngSize(buf) : jpgSize(buf);
  return got[0] === w && got[1] === h;
}));

// Motion.
await graphic(page, long);
await page.click('[data-testid=export-open]');
try {
  await grab(page, () => page.click('[data-testid=export-mp4]'), 'announcement.mp4');
  const info = JSON.parse(execFileSync('ffprobe', ['-v', 'error', '-show_streams', '-of', 'json', `${OUT}/announcement.mp4`]).toString());
  const v = info.streams[0];
  check('MP4 is silent H.264 1080×1350, 7s', info.streams.length === 1 && v.codec_name === 'h264' && v.width === 1080 && v.height === 1350 && Math.abs(+v.duration - 7) < 0.1,
    `${v.codec_name} ${v.width}x${v.height} ${(+v.duration).toFixed(2)}s, ${info.streams.length} stream`);
} catch (e) { check('MP4 export', false, e.message); }
const seq = unzipSync(new Uint8Array(await grab(page, () => page.getByRole('button', { name: 'Transparent PNG sequence' }).click(), 'sequence.zip')));
const frames = Object.keys(seq).sort();
const last = await alphaInfo(page, Buffer.from(seq[frames.at(-1)]));
check('alpha sequence has 210 frames with clear corners', frames.length === 210 && last.corners.every(v => v === 0), `${frames.length} frames`);
rmSync(`${OUT}/sequence.zip`);
await page.getByRole('button', { name: 'Close' }).click();

// Empty event: missing portraits.
await page.getByRole('button', { name: 'Events' }).click();
await page.getByRole('button', { name: 'New event' }).click();
await page.waitForTimeout(800);
check('missing portraits raise a warning and still export', /no portrait/.test(await warnings(page)) && pngSize(await exportCurrent(page, 'empty.png'))[0] === 1080);
await page.getByRole('button', { name: 'Events' }).click();
await page.locator('.library li').first().waitFor();
const lib = await page.locator('.library li').allInnerTexts();
check('earlier event is still in the library', lib.length === 2, lib.map(t => t.replace(/\n/g, ' / ')).join(' || '));
await page.getByRole('button', { name: 'Close' }).click();

// Reload keeps work.
await page.reload(); await page.waitForSelector('[data-testid=preview]'); await page.waitForTimeout(800);
check('reload restores the last event', (await page.locator('.match').count()) === 1);

// Responsive.
for (const [w, h, label] of [[390, 844, 'phone'], [1024, 768, 'tablet'], [1440, 900, 'desktop']]) {
  const m = await openApp({ width: w, height: h });
  const overflow = await m.evaluate(() => document.documentElement.scrollWidth - innerWidth);
  check(`no horizontal overflow on ${label}`, overflow <= 0, `${overflow}px`);
  await m.screenshot({ path: `${OUT}/ui_${label}.png`, fullPage: label === 'phone' });
}

check('no page or console errors', !errors.length, errors.slice(0, 3).join(' | '));
rmSync(`${OUT}/tmp.png`, { force: true });
await browser.close();
const failed = results.filter(r => !r[0]).length;
console.log(`\n${results.length - failed}/${results.length} passed`);
process.exit(failed ? 1 : 0);
