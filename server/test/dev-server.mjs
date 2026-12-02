// Локальный сервер аккаунтов для разработки: node --experimental-strip-types test/dev-server.mjs
import http from 'node:http';
import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs';
const { default: worker } = await import('../src/index.ts');
const sql = new DatabaseSync(':memory:');
sql.exec(fs.readFileSync(new URL('../schema.sql', import.meta.url), 'utf8'));
const stmt = (q, a = []) => ({ bind: (...v) => stmt(q, v), first: async () => sql.prepare(q).get(...a) ?? null, run: async () => sql.prepare(q).run(...a) });
const env = { DB: { prepare: (q) => stmt(q), batch: async (l) => { for (const s of l) await s.run(); } }, ALLOWED_ORIGINS: process.env.ORIGINS || 'http://localhost:4173,http://localhost:5173' };
http.createServer(async (req, res) => {
  const chunks = []; for await (const c of req) chunks.push(c);
  const body = chunks.length ? Buffer.concat(chunks) : undefined;
  const r = await worker.fetch(new Request('http://localhost:8787' + req.url, { method: req.method, headers: req.headers, body: ['GET', 'HEAD'].includes(req.method) ? undefined : body }), env);
  res.writeHead(r.status, Object.fromEntries(r.headers)); res.end(Buffer.from(await r.arrayBuffer()));
}).listen(8787, () => console.log('DALIA accounts dev server: http://localhost:8787'));
