import { newMatch, newProject, uid, type Match, type Project } from './model';
import type { AssetMap } from './render/images';
import { rng } from './render/themes';
import { importImage } from './store';

type G = CanvasRenderingContext2D;
const shape = (g: G, pts: number[][], c: string) => {
  g.fillStyle = c;
  g.beginPath();
  pts.forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
  g.closePath();
  g.fill();
};
const toBlob = (c: HTMLCanvasElement, type = 'image/png') => new Promise<Blob>(r => c.toBlob(b => r(b!), type, 0.92));

/**
 * Faceted mannequin built from polygons: a stand-in with a head, shoulders and
 * arms so crop behaviour can be judged, without resembling any real person.
 */
export function mannequin(seed: number, w = 1400, h = 1900, backdrop?: string): HTMLCanvasElement {
  const c = document.createElement('canvas');
  c.width = w; c.height = h;
  const g = c.getContext('2d')!;
  if (backdrop) { g.fillStyle = backdrop; g.fillRect(0, 0, w, h); }
  const r = rng(seed * 7919);
  const u = h / 1900, cx = w / 2;
  const P = (pts: number[][]) => pts.map(([x, y]) => [cx + x * u, y * u]);
  const tone = (l: number) => `hsl(${205 + (seed % 5) * 9} 6% ${l}%)`;
  const wide = 0.9 + r() * 0.25;
  const S = (pts: number[][]) => P(pts.map(([x, y]) => [x * wide, y]));
  // torso
  shape(g, S([[-120, 540], [120, 540], [420, 660], [300, 1200], [250, 1900], [-250, 1900], [-300, 1200], [-420, 660]]), tone(34));
  shape(g, S([[0, 560], [120, 540], [420, 660], [300, 1200], [250, 1900], [0, 1900]]), tone(24));
  shape(g, S([[-330, 690], [-10, 760], [-20, 960], [-270, 920]]), tone(46));
  shape(g, S([[330, 690], [10, 760], [20, 960], [270, 920]]), tone(33));
  // arms
  const flex = r() * 90;
  for (const d of [-1, 1]) {
    shape(g, S([[d * 340, 640], [d * 500, 760], [d * (560 + flex), 1150], [d * (430 + flex), 1190], [d * 300, 860]]), tone(d < 0 ? 44 : 28));
    shape(g, S([[d * (560 + flex), 1150], [d * (430 + flex), 1190], [d * 300, 1520], [d * 400, 1580]]), tone(d < 0 ? 36 : 22));
  }
  // neck and head
  shape(g, P([[-95, 420], [95, 420], [125, 570], [0, 640], [-125, 570]]), tone(30));
  const head = [[-70, 130], [70, 130], [160, 230], [150, 390], [80, 490], [0, 520], [-80, 490], [-150, 390], [-160, 230]];
  shape(g, P(head), tone(48));
  shape(g, P([[0, 130], [70, 130], [160, 230], [150, 390], [80, 490], [0, 520]]), tone(36));
  shape(g, P([[-120, 270], [120, 270], [100, 320], [-100, 320]]), tone(16));
  return c;
}

function sampleLogo(): HTMLCanvasElement {
  const c = document.createElement('canvas');
  c.width = 1100; c.height = 360;
  const g = c.getContext('2d')!;
  g.strokeStyle = g.fillStyle = '#f5f5f2';
  g.lineWidth = 16;
  g.beginPath();
  [[180, 20], [330, 100], [330, 260], [180, 340], [30, 260], [30, 100]].forEach(([x, y], i) => (i ? g.lineTo(x, y) : g.moveTo(x, y)));
  g.closePath();
  g.stroke();
  g.font = '400 150px Anton';
  g.textAlign = 'center';
  g.fillText('IG', 180, 235);
  g.textAlign = 'left';
  g.font = '400 168px Anton';
  g.fillText('IRONGATE', 390, 200);
  g.font = '600 76px "Barlow Condensed"';
  [...'PRO WRESTLING'].reduce((x, ch) => { g.fillText(ch, x, 310); return x + g.measureText(ch).width + 17; }, 394);
  return c;
}

/** Entirely fictional event for trying the tool. */
export async function demoProject(assets: AssetMap): Promise<Project> {
  const p = newProject();
  p.event = { title: 'Cold Front', date: '2027-02-13', time: 'Bell 7:30 PM', venue: 'The Foundry Hall', city: 'Millbrook', broadcast: '' };
  p.brand = { ...p.brand, name: 'Irongate Pro Wrestling', primary: '#b3121f', secondary: '#16405c', accent: '#c9a86a' };
  p.brand.logoAssetId = (await importImage(await toBlob(sampleLogo()), 'sample-logo.png', assets)).id;
  let seed = 3;
  const add = async (m: Match, side: 0 | 1, i: number, name: string) => {
    const s = seed++;
    const meta = await importImage(await toBlob(mannequin(s)), `sample-figure-${s}.png`, assets);
    m.sides[side].wrestlers[i] = { id: uid(), name, assetId: meta.id };
  };
  const opener = newMatch('singles');
  opener.stipulation = 'One Fall • 15 Minute Limit';
  await add(opener, 0, 0, 'June Harlow');
  await add(opener, 1, 0, 'Mara Voss');
  const tag = newMatch('tag');
  tag.championship = 'Irongate Tag Team Championship';
  tag.sides[0].teamName = 'The Night Shift';
  tag.sides[1].teamName = 'Salt & Iron';
  await add(tag, 0, 0, 'Cole Mercer');
  await add(tag, 0, 1, 'Tobias Finch');
  await add(tag, 1, 0, 'Bruno Reyes');
  await add(tag, 1, 1, 'Ezra Pike');
  const main = newMatch('singles');
  main.championship = 'Irongate Heavyweight Championship';
  main.stipulation = 'No Disqualification';
  await add(main, 0, 0, 'Rex Calloway');
  await add(main, 1, 0, 'Dante Vale');
  main.winner = 1;
  main.newChampion = true;
  p.matches = [opener, tag, main];
  p.mainEventId = main.id;
  return p;
}
