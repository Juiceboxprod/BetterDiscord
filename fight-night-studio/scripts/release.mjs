// release/FightNightStudio.html            distributable: no private assets
// deliverables/FightNightStudio-MadMotion.html  private copy, if ./private-brand exists
import { copyFileSync, existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';

mkdirSync('release', { recursive: true });
copyFileSync('dist/index.html', 'release/FightNightStudio.html');

if (existsSync('private-brand')) {
  const files = readdirSync('private-brand');
  const data = (f, mime) => `data:${mime};base64,${readFileSync('private-brand/' + f).toString('base64')}`;
  const logo = files.find(f => /^logo\.(png|svg|webp)$/i.test(f));
  const font = files.find(f => /\.(ttf|otf|woff2?)$/i.test(f));
  const brand = {};
  if (logo) brand.logo = data(logo, logo.endsWith('svg') ? 'image/svg+xml' : `image/${logo.split('.').pop()}`);
  if (font) brand.font = { family: 'Art Dystopia', data: data(font, 'font/' + font.split('.').pop()) };
  if (logo || font) {
    mkdirSync('deliverables', { recursive: true });
    const tag = `<script>window.__STUDIO_BRAND__=${JSON.stringify(brand)}</script>`;
    const html = readFileSync('dist/index.html', 'utf8');
    writeFileSync('deliverables/FightNightStudio-MadMotion.html', html.replace('<head>', () => '<head>' + tag));
    console.log(`private build written (logo: ${!!logo}, font: ${!!font})`);
  }
}
console.log('release/FightNightStudio.html written');
