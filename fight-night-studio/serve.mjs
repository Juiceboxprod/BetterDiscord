// Zero-dependency local server: `node serve.mjs`, then open the printed address.
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { existsSync } from 'node:fs';

const port = Number(process.env.PORT) || 4173;
const file = ['deliverables/FightNightStudio-MadMotion.html', 'release/FightNightStudio.html', 'FightNightStudio.html'].find(existsSync);
if (!file) { console.error('No build found. Run: npm install && npm run build'); process.exit(1); }
createServer(async (req, res) => {
  if (req.url !== '/' && req.url !== '/index.html') { res.writeHead(404).end(); return; }
  res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' }).end(await readFile(file));
}).listen(port, '127.0.0.1', () => console.log(`Fight Night Studio: http://localhost:${port}`));
