// Интеграционный тест Worker: настоящий код + D1-совместимая обёртка над node:sqlite.
// Запуск из папки server/: node test/worker.test.mjs (Node 22+).
import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs';
import { createHmac, createHash, generateKeyPairSync, createSign } from 'node:crypto';
const { default: worker } = await import('../src/index.js');
const sql = new DatabaseSync(':memory:');
sql.exec(fs.readFileSync(new URL('../schema.sql', import.meta.url), 'utf8'));
const stmt = (q, args = []) => ({ bind: (...v) => stmt(q, v), first: async () => sql.prepare(q).get(...args) ?? null, run: async () => { const x = sql.prepare(q).run(...args); return { meta: { changes: Number(x.changes) } }; } });
const BOT_TOKEN = '123456:TEST-token-for-unit-tests-only';
const CLIENT_ID = 'test-client.apps.googleusercontent.com';
const sent = [];
const fakeTg = async (url, init) => { const m = url.split('/').pop(); const b = JSON.parse(init.body); sent.push({ m, b }); return new Response(JSON.stringify(m === 'getWebhookInfo' ? { ok: true, result: { url: '' } } : { ok: true, result: true })); };
const env = { FETCH: fakeTg, DB: { prepare: (q) => stmt(q), batch: async (l) => { for (const s of l) await s.run(); } }, ALLOWED_ORIGINS: 'https://broot-ai.github.io', TELEGRAM_BOT: 'dalia_test_bot', TELEGRAM_BOT_TOKEN: BOT_TOKEN, GOOGLE_CLIENT_ID: CLIENT_ID };
const call = async (method, path, body, token, origin = 'https://broot-ai.github.io', ip = '1.2.3.4') => {
  const res = await worker.fetch(new Request('https://api.test' + path, { method, body: body ? JSON.stringify(body) : undefined,
    headers: { 'content-type': 'application/json', origin, 'cf-connecting-ip': ip, ...(token ? { authorization: 'Bearer ' + token } : {}) } }), env);
  return { status: res.status, body: await res.json().catch(() => null), cors: res.headers.get('access-control-allow-origin') };
};
let fails = 0;
const ok = (c, n) => { console.log((c ? 'ok   ' : 'FAIL ') + n); if (!c) fails++; };
const now = Math.floor(Date.now() / 1000);

// --- Telegram Login Widget: подпись как в документации Telegram
const tgSign = (f) => {
  const check = Object.keys(f).sort().map((k) => `${k}=${f[k]}`).join('\n');
  return { ...f, hash: createHmac('sha256', createHash('sha256').update(BOT_TOKEN).digest()).update(check).digest('hex') };
};
const tgUser = tgSign({ id: 6254951831, first_name: 'Rayana', username: 'rayana', auth_date: now });
let r = await call('GET', '/config');
ok(r.body.telegramBot === 'dalia_test_bot' && r.body.googleClientId === CLIENT_ID, '/config отдаёт имя бота и Google Client ID');
r = await call('POST', '/auth/telegram', tgUser);
ok(r.status === 200 && r.body.token && r.body.name === 'Rayana', 'вход через Telegram с правильной подписью');
const t1 = r.body.token;
ok(r.cors === 'https://broot-ai.github.io', 'CORS для сайта Dália');
ok((await call('POST', '/auth/telegram', { ...tgUser, first_name: 'Hacker' })).status === 401, 'подделанные данные Telegram отклонены');
ok((await call('POST', '/auth/telegram', tgSign({ id: 1, first_name: 'Old', auth_date: now - 3 * 86400 }))).status === 401, 'устаревшая подпись Telegram отклонена');
r = await call('POST', '/auth/telegram', tgUser);
ok(r.status === 200 && sql.prepare('SELECT count(*) n FROM users').get().n === 1, 'повторный вход — тот же аккаунт');

// --- Telegram Mini App initData
const wa = (() => {
  const p = new URLSearchParams({ auth_date: String(now), query_id: 'AAA', user: JSON.stringify({ id: 6254951831, first_name: 'Rayana' }) });
  const check = [...p.entries()].sort(([a], [b]) => (a < b ? -1 : 1)).map(([k, v]) => `${k}=${v}`).join('\n');
  const secret = createHmac('sha256', 'WebAppData').update(BOT_TOKEN).digest();
  p.set('hash', createHmac('sha256', secret).update(check).digest('hex'));
  return p.toString();
})();
r = await call('POST', '/auth/telegram-webapp', { initData: wa });
ok(r.status === 200 && sql.prepare('SELECT count(*) n FROM users').get().n === 1, 'Mini App: тот же пользователь Telegram');
ok((await call('POST', '/auth/telegram-webapp', { initData: wa.replace('Rayana', 'Evil') })).status === 401, 'Mini App: подделка отклонена');

// --- Google: свой ключ RS256 и подменённые ключи Google
const { privateKey, publicKey } = generateKeyPairSync('rsa', { modulusLength: 2048 });
const jwk = { ...publicKey.export({ format: 'jwk' }), kid: 'k1', alg: 'RS256', use: 'sig' };
const realFetch = globalThis.fetch;
globalThis.fetch = async (u) => (String(u).includes('googleapis.com/oauth2/v3/certs') ? new Response(JSON.stringify({ keys: [jwk] }), { headers: { 'cache-control': 'max-age=600' } }) : realFetch(u));
const b64u = (o) => Buffer.from(typeof o === 'string' ? o : JSON.stringify(o)).toString('base64url');
const jwt = (payload, kid = 'k1') => {
  const head = b64u({ alg: 'RS256', kid, typ: 'JWT' }) + '.' + b64u(payload);
  return head + '.' + createSign('RSA-SHA256').update(head).sign(privateKey).toString('base64url');
};
const g = { iss: 'https://accounts.google.com', aud: CLIENT_ID, sub: '1099', name: 'Rayana G', exp: now + 3600 };
r = await call('POST', '/auth/google', { credential: jwt(g) });
ok(r.status === 200 && r.body.name === 'Rayana G', 'вход через Google с правильной подписью');
const tg = r.body.token;
ok((await call('POST', '/auth/google', { credential: jwt({ ...g, aud: 'other-app' }) })).status === 401, 'Google: чужое приложение (aud) отклонено');
ok((await call('POST', '/auth/google', { credential: jwt({ ...g, exp: now - 3600 }) })).status === 401, 'Google: просроченный токен отклонён');
const forged = jwt(g).split('.'); forged[1] = b64u({ ...g, sub: 'evil' });
ok((await call('POST', '/auth/google', { credential: forged.join('.') })).status === 401, 'Google: подделанная подпись отклонена');
ok(sql.prepare("SELECT count(*) n FROM users WHERE provider='google'").get().n === 1, 'Google и Telegram — разные аккаунты');

// --- Прогресс
const progress = { v: 1, xp: 42, lessons: { intro: { done: true } } };
r = await call('GET', '/progress', null, t1);
ok(r.status === 200 && r.body.data === null, 'прогресса ещё нет');
ok((await call('PUT', '/progress', { data: progress, savedAt: 1000 }, t1)).status === 200, 'сохранение прогресса');
r = await call('GET', '/progress', null, t1);
ok(r.body.data.xp === 42 && r.body.savedAt === 1000, 'чтение прогресса');
ok((await call('GET', '/progress', null, tg)).body.data === null, 'аккаунты не видят прогресс друг друга');
ok((await call('PUT', '/progress', { data: { foo: 1 }, savedAt: 2 }, t1)).status === 400, 'неверный формат отклонён');
ok((await call('GET', '/progress', null, 'wrong-token')).status === 401, 'чужой токен не проходит');
ok(!JSON.stringify(sql.prepare('SELECT * FROM sessions').all()).includes(t1), 'токены не хранятся в открытом виде');
ok((await call('POST', '/auth/logout', null, t1)).status === 200 && (await call('GET', '/progress', null, t1)).status === 401, 'выход отзывает токен');
let limited = false;
for (let i = 0; i < 35; i++) { const x = await call('POST', '/auth/telegram', { hash: 'x' }, null, undefined, '9.9.9.9'); if (x.status === 429) limited = true; }
ok(limited, 'ограничение попыток входа');
ok((await call('DELETE', '/account', null, tg)).status === 200 && sql.prepare("SELECT count(*) n FROM users WHERE provider='google'").get().n === 0, 'удаление аккаунта');
ok(!(await call('GET', '/config', null, null, 'https://evil.example')).cors, 'нет CORS для чужого сайта');

// --- Вход через бота (Telegram Bot API)
r = await call('GET', '/config');
ok(r.body.botLogin === true, '/config сообщает, что вход через бота включён');
r = await call('POST', '/auth/bot/start', {}, null, undefined, '5.5.5.5');
ok(r.status === 200 && /^https:\/\/t\.me\/dalia_test_bot\?start=login_[A-Za-z0-9_-]+$/.test(r.body.link) && r.body.secret, 'старт входа через бота: ссылка и секрет');
ok(sent.some((x) => x.m === 'setWebhook' && x.b.url === 'https://api.test/tg/webhook' && x.b.secret_token), 'вебхук бота подключается автоматически');
const { nonce, secret } = r.body;
const hook = async (upd, secretTok) => (await worker.fetch(new Request('https://api.test/tg/webhook', { method: 'POST', body: JSON.stringify(upd), headers: { 'content-type': 'application/json', ...(secretTok ? { 'x-telegram-bot-api-secret-token': secretTok } : {}) } }), env)).status;
const wsecret = sent.find((x) => x.m === 'setWebhook').b.secret_token;
ok((await hook({ message: { text: '/start login_' + nonce, chat: { id: 7, type: 'private' }, from: { id: 7 } } })) === 403, 'вебхук без секрета отклонён');
ok((await call('POST', '/auth/bot/poll', { nonce, secret })).body.status === 'pending', 'до подтверждения — ожидание');
ok((await hook({ message: { text: '/start login_' + nonce, chat: { id: 6254951831, type: 'private' }, from: { id: 6254951831 } } }, wsecret)) === 200
  && sent.some((x) => x.m === 'sendMessage' && x.b.reply_markup?.inline_keyboard?.[0]?.[0]?.callback_data === 'ok:' + nonce), 'бот спрашивает подтверждение');
ok((await call('POST', '/auth/bot/poll', { nonce, secret: 'wrong' })).status === 404, 'чужой секрет не даёт войти');
await hook({ callback_query: { id: 'q1', data: 'ok:' + nonce, from: { id: 6254951831, first_name: 'Rayana' }, message: { chat: { id: 6254951831 }, message_id: 3 } } }, wsecret);
r = await call('POST', '/auth/bot/poll', { nonce, secret });
ok(r.body.status === 'ok' && r.body.token && r.body.name === 'Rayana', 'после «Да, войти» приложение получает вход');
ok(sql.prepare("SELECT count(*) n FROM users WHERE provider='telegram' AND subject='6254951831'").get().n === 1, 'тот же аккаунт, что и при входе через виджет на сайте');
ok((await call('POST', '/auth/bot/poll', { nonce, secret })).body.status === 'expired', 'ссылка одноразовая');
ok((await call('GET', '/progress', null, r.body.token)).status === 200, 'сессия из бота работает для прогресса');
const r2 = await call('POST', '/auth/bot/start', {}, null, undefined, '5.5.5.6');
await hook({ callback_query: { id: 'q2', data: 'no:' + r2.body.nonce, from: { id: 1 }, message: { chat: { id: 1 }, message_id: 4 } } }, wsecret);
ok((await call('POST', '/auth/bot/poll', { nonce: r2.body.nonce, secret: r2.body.secret })).body.status === 'expired', '«Отмена» закрывает вход');
console.log(fails ? `\n${fails} FAILED` : '\nВсе проверки пройдены');
process.exit(fails ? 1 : 0);
