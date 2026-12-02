// Интеграционный тест Worker: настоящий код + D1-совместимая обёртка над node:sqlite.
// Запуск: node --experimental-strip-types test/worker.test.mjs (Node 22+), из папки server/.
import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs';
const { default: worker } = await import('../src/index.ts');
const sql = new DatabaseSync(':memory:');
sql.exec(fs.readFileSync(new URL('../schema.sql', import.meta.url), 'utf8'));
const stmt = (q, args = []) => ({
  bind: (...v) => stmt(q, v),
  first: async () => sql.prepare(q).get(...args) ?? null,
  run: async () => sql.prepare(q).run(...args),
});
const env = { DB: { prepare: (q) => stmt(q), batch: async (list) => { for (const s of list) await s.run(); } }, ALLOWED_ORIGINS: 'https://dalia.app' };
const call = async (method, path, body, token, origin = 'https://dalia.app') => {
  const res = await worker.fetch(new Request('https://api.test' + path, {
    method, body: body ? JSON.stringify(body) : undefined,
    headers: { 'content-type': 'application/json', origin, 'cf-connecting-ip': '1.2.3.4', ...(token ? { authorization: 'Bearer ' + token } : {}) },
  }), env);
  return { status: res.status, body: await res.json().catch(() => null), cors: res.headers.get('access-control-allow-origin') };
};
let fails = 0;
const ok = (cond, name) => { console.log((cond ? 'ok   ' : 'FAIL ') + name); if (!cond) fails++; };

const progress = { v: 1, xp: 42, lessons: { intro: { done: true } } };
let r = await call('POST', '/auth/register', { email: 'Test@Example.com', password: 'secret123' });
ok(r.status === 201 && r.body.token && r.body.email === 'test@example.com', 'регистрация, email приводится к нижнему регистру');
ok(r.cors === 'https://dalia.app', 'CORS для разрешённого адреса');
const t1 = r.body.token;
ok((await call('POST', '/auth/register', { email: 'test@example.com', password: 'secret123' })).status === 409, 'повторная регистрация отклонена');
ok((await call('POST', '/auth/register', { email: 'bad', password: 'secret123' })).status === 400, 'некорректный email');
ok((await call('POST', '/auth/register', { email: 'a@b.cd', password: 'short' })).status === 400, 'короткий пароль');
r = await call('GET', '/progress', null, t1);
ok(r.status === 200 && r.body.data === null, 'прогресса ещё нет');
ok((await call('PUT', '/progress', { data: progress, savedAt: 1000 }, t1)).status === 200, 'сохранение прогресса');
r = await call('GET', '/progress', null, t1);
ok(r.status === 200 && r.body.data.xp === 42 && r.body.savedAt === 1000, 'чтение прогресса');
ok((await call('PUT', '/progress', { data: { foo: 1 }, savedAt: 2 }, t1)).status === 400, 'неверный формат отклонён');
ok((await call('GET', '/progress', null, 'wrong-token')).status === 401, 'чужой токен не проходит');
ok((await call('POST', '/auth/login', { email: 'test@example.com', password: 'wrongpass' })).status === 401, 'неверный пароль');
r = await call('POST', '/auth/login', { email: 'test@example.com', password: 'secret123' });
ok(r.status === 200 && r.body.token && r.body.token !== t1, 'вход выдаёт новый токен');
const t2 = r.body.token;
ok((await call('GET', '/progress', null, t2)).body.data.xp === 42, 'прогресс виден со второго устройства');
const stored = sql.prepare('SELECT pass_hash, token_hash FROM users, sessions LIMIT 1').get();
ok(!JSON.stringify(sql.prepare('SELECT * FROM users').all()).includes('secret123') && !JSON.stringify(sql.prepare('SELECT * FROM sessions').all()).includes(t1), 'пароль и токены не хранятся в открытом виде');
ok((await call('POST', '/auth/logout', null, t1)).status === 200 && (await call('GET', '/progress', null, t1)).status === 401, 'выход отзывает токен');
let limited = false;
for (let i = 0; i < 12; i++) { const x = await call('POST', '/auth/login', { email: 'test@example.com', password: 'nope-nope' }); if (x.status === 429) limited = true; }
ok(limited, 'ограничение попыток входа');
ok((await call('DELETE', '/account', null, t2)).status === 200, 'удаление аккаунта');
ok(sql.prepare('SELECT count(*) n FROM users').get().n === 0 && sql.prepare('SELECT count(*) n FROM progress').get().n === 0, 'данные удалены');
r = await call('POST', '/auth/register', { email: 'x@y.zz', password: 'secret123' }, null, 'https://evil.example');
ok(!r.cors, 'нет CORS для чужого сайта');
void stored;
console.log(fails ? `\n${fails} FAILED` : '\nВсе проверки пройдены');
process.exit(fails ? 1 : 0);
