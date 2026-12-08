// Dev server for the design mockups. No dependencies.
// node design/serve.mjs [port]   → http://localhost:5180/
// Serves design/, opens the newest mockup-vN at /, and reloads the page when a file changes.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.dirname(fileURLToPath(import.meta.url));
const PORT = Number(process.argv[2] || process.env.PORT || 5180);
const TYPES = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.mjs': 'text/javascript',
  '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml', '.png': 'image/png',
  '.jpg': 'image/jpeg', '.woff2': 'font/woff2', '.md': 'text/plain; charset=utf-8', '.txt': 'text/plain; charset=utf-8',
};
const RELOAD = `<script>(()=>{const s=new EventSource('/__reload');s.onmessage=()=>location.reload();})();</script>`;
const clients = new Set();

const newest = () => fs.readdirSync(ROOT)
  .filter(d => /^mockup-v\d+$/.test(d))
  .sort((a, b) => Number(b.slice(8)) - Number(a.slice(8)))[0];

http.createServer((req, res) => {
  const url = decodeURIComponent(req.url.split('?')[0]);
  if (url === '/__reload') {
    res.writeHead(200, { 'Content-Type': 'text/event-stream', 'Cache-Control': 'no-cache', Connection: 'keep-alive' });
    res.write(': hi\n\n');
    clients.add(res);
    req.on('close', () => clients.delete(res));
    return;
  }
  if (url === '/') {
    const m = newest();
    res.writeHead(302, { Location: m ? `/${m}/` : '/serve.mjs' });
    return res.end();
  }
  let file = path.join(ROOT, path.normalize(url));
  if (!file.startsWith(ROOT)) { res.writeHead(403); return res.end(); }
  if (fs.existsSync(file) && fs.statSync(file).isDirectory()) {
    if (!url.endsWith('/')) { res.writeHead(301, { Location: url + '/' }); return res.end(); }
    file = path.join(file, 'index.html');
  }
  fs.readFile(file, (err, buf) => {
    if (err) { res.writeHead(404); return res.end('Not found'); }
    const ext = path.extname(file);
    res.writeHead(200, { 'Content-Type': TYPES[ext] || 'application/octet-stream', 'Cache-Control': 'no-store' });
    res.end(ext === '.html' ? buf.toString().replace(/<\/body>/i, RELOAD + '</body>') : buf);
  });
}).listen(PORT, () => console.log(`Mockups: http://localhost:${PORT}/  (newest: ${newest() || 'none'})`));

let timer;
fs.watch(ROOT, { recursive: true }, (_, name) => {
  if (!name || name.includes('shots')) return;
  clearTimeout(timer);
  timer = setTimeout(() => { for (const c of clients) c.write('data: reload\n\n'); }, 80);
});
