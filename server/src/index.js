// Dália — сервер аккаунтов (Cloudflare Worker + D1). Обычный JavaScript: можно вставить в редактор Cloudflare как есть.
//
// Вход без паролей:
//   • Telegram Login Widget — подпись проверяется ключом SHA-256(токен бота) (документация Telegram);
//   • Telegram Mini App (initData) — ключ HMAC-SHA256("WebAppData", токен бота);
//   • Google (Sign in with Google) — ID-токен (JWT, RS256) проверяется по открытым ключам Google.
//
// Эндпоинты:
//   GET    /config                      → {telegramBot, googleClientId}  (что показывать на кнопках входа)
//   POST   /auth/telegram  {…поля виджета, hash} → {token, name}
//   POST   /auth/telegram-webapp {initData}       → {token, name}
//   POST   /auth/google    {credential}           → {token, name}
//   POST   /auth/logout    (Bearer)                → {ok}
//   GET    /progress       (Bearer)                → {data, savedAt}  (data: null, если прогресса ещё нет)
//   PUT    /progress       (Bearer) {data, savedAt} → {ok, savedAt}
//   DELETE /account        (Bearer)                → {ok}
//
// Переменные окружения: DB (D1), ALLOWED_ORIGINS (через запятую), TELEGRAM_BOT (имя бота без @),
// GOOGLE_CLIENT_ID; секрет TELEGRAM_BOT_TOKEN (задаётся в настройках Worker, в коде его нет).
// Безопасность: сессии — случайный токен, в базе только его SHA-256; ограничение попыток; CORS только для своих сайтов.

const SESSION_DAYS = 180;
const MAX_PROGRESS = 512 * 1024;
const AUTH_MAX_AGE = 24 * 3600; // подпись Telegram действительна сутки
const enc = new TextEncoder();
const b64 = (u8) => btoa(String.fromCharCode(...u8));
const hex = (buf) => [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('');
const sha256b64 = async (s) => b64(new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode(s))));

function safeEqual(a, b) {
  if (typeof a !== 'string' || typeof b !== 'string' || a.length !== b.length) return false;
  let r = 0;
  for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}
async function hmac(keyBytes, data) {
  const key = await crypto.subtle.importKey('raw', keyBytes, { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return crypto.subtle.sign('HMAC', key, enc.encode(data));
}

// ---------- Telegram ----------
/** Проверка данных Telegram Login Widget. Возвращает пользователя или null. */
async function verifyTelegramWidget(fields, botToken, now = Math.floor(Date.now() / 1000)) {
  if (!botToken || !fields || typeof fields.hash !== 'string') return null;
  const allowed = ['id', 'first_name', 'last_name', 'username', 'photo_url', 'auth_date'];
  const check = Object.keys(fields).filter((k) => allowed.includes(k) && fields[k] !== undefined && fields[k] !== null)
    .sort().map((k) => `${k}=${fields[k]}`).join('\n');
  const secret = await crypto.subtle.digest('SHA-256', enc.encode(botToken));
  const sig = hex(await hmac(new Uint8Array(secret), check));
  if (!safeEqual(sig, fields.hash)) return null;
  const age = now - Number(fields.auth_date);
  if (!(age >= -60 && age <= AUTH_MAX_AGE)) return null;
  return { subject: String(fields.id), name: [fields.first_name, fields.last_name].filter(Boolean).join(' ') || fields.username || 'Telegram' };
}
/** Проверка initData Telegram Mini App. */
async function verifyTelegramWebApp(initData, botToken, now = Math.floor(Date.now() / 1000)) {
  if (!botToken || typeof initData !== 'string') return null;
  const p = new URLSearchParams(initData);
  const hash = p.get('hash');
  if (!hash) return null;
  p.delete('hash');
  const check = [...p.entries()].sort(([a], [b]) => (a < b ? -1 : 1)).map(([k, v]) => `${k}=${v}`).join('\n');
  const secret = await hmac(enc.encode('WebAppData'), botToken);
  const sig = hex(await hmac(new Uint8Array(secret), check));
  if (!safeEqual(sig, hash)) return null;
  const age = now - Number(p.get('auth_date'));
  if (!(age >= -60 && age <= AUTH_MAX_AGE)) return null;
  let u;
  try { u = JSON.parse(p.get('user') || 'null'); } catch { return null; }
  if (!u || !u.id) return null;
  return { subject: String(u.id), name: [u.first_name, u.last_name].filter(Boolean).join(' ') || u.username || 'Telegram' };
}

// ---------- Google ----------
let jwksCache = { keys: null, until: 0 };
async function googleKeys(fetchImpl) {
  if (jwksCache.keys && Date.now() < jwksCache.until) return jwksCache.keys;
  const res = await fetchImpl('https://www.googleapis.com/oauth2/v3/certs');
  if (!res.ok) throw new Error('jwks');
  const body = await res.json();
  const maxAge = Number((res.headers.get('cache-control') || '').match(/max-age=(\d+)/)?.[1] || 3600);
  jwksCache = { keys: body.keys || [], until: Date.now() + Math.min(maxAge, 86400) * 1000 };
  return jwksCache.keys;
}
const b64urlToBytes = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/') + '==='.slice((s.length + 3) % 4)), (c) => c.charCodeAt(0));
/** Проверка ID-токена Google. */
async function verifyGoogle(credential, clientId, fetchImpl = fetch, now = Math.floor(Date.now() / 1000)) {
  if (!clientId || typeof credential !== 'string') return null;
  const parts = credential.split('.');
  if (parts.length !== 3) return null;
  let header, payload;
  try {
    header = JSON.parse(new TextDecoder().decode(b64urlToBytes(parts[0])));
    payload = JSON.parse(new TextDecoder().decode(b64urlToBytes(parts[1])));
  } catch { return null; }
  if (header.alg !== 'RS256') return null;
  const jwk = (await googleKeys(fetchImpl)).find((k) => k.kid === header.kid);
  if (!jwk) return null;
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  const ok = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64urlToBytes(parts[2]), enc.encode(parts[0] + '.' + parts[1]));
  if (!ok) return null;
  if (!['accounts.google.com', 'https://accounts.google.com'].includes(payload.iss)) return null;
  if (payload.aud !== clientId) return null;
  if (!(Number(payload.exp) > now - 60)) return null;
  if (!payload.sub) return null;
  return { subject: String(payload.sub), name: payload.name || payload.email || 'Google' };
}


// ---------- Общее ----------
function cors(req, env) {
  const origin = req.headers.get('origin') || '';
  const allowed = String(env.ALLOWED_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean);
  return {
    ...(allowed.includes(origin) ? { 'access-control-allow-origin': origin, vary: 'origin' } : {}),
    'access-control-allow-methods': 'GET,POST,PUT,DELETE,OPTIONS',
    'access-control-allow-headers': 'content-type,authorization',
    'access-control-max-age': '86400',
  };
}
const json = (body, status, h) => new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json; charset=utf-8', ...h } });

async function rateLimit(env, key, limit, windowMs) {
  const now = Date.now();
  const row = await env.DB.prepare('SELECT count, window_start FROM attempts WHERE key = ?').bind(key).first();
  if (!row || now - row.window_start > windowMs) {
    await env.DB.prepare('INSERT OR REPLACE INTO attempts (key, count, window_start) VALUES (?, 1, ?)').bind(key, now).run();
    return true;
  }
  if (row.count >= limit) return false;
  await env.DB.prepare('UPDATE attempts SET count = count + 1 WHERE key = ?').bind(key).run();
  return true;
}
async function newSession(env, userId) {
  const token = b64(crypto.getRandomValues(new Uint8Array(32))).replace(/[+/=]/g, (c) => ({ '+': '-', '/': '_', '=': '' })[c]);
  const now = Date.now();
  await env.DB.prepare('INSERT INTO sessions (token_hash, user_id, created_at, expires_at) VALUES (?, ?, ?, ?)')
    .bind(await sha256b64(token), userId, now, now + SESSION_DAYS * 86_400_000).run();
  return token;
}
async function userFor(env, provider, ident) {
  const row = await env.DB.prepare('SELECT id FROM users WHERE provider = ? AND subject = ?').bind(provider, ident.subject).first();
  if (row) {
    await env.DB.prepare('UPDATE users SET name = ? WHERE id = ?').bind(String(ident.name).slice(0, 80), row.id).run();
    return row.id;
  }
  const id = crypto.randomUUID();
  await env.DB.prepare('INSERT INTO users (id, provider, subject, name, created_at) VALUES (?, ?, ?, ?, ?)')
    .bind(id, provider, ident.subject, String(ident.name).slice(0, 80), Date.now()).run();
  return id;
}
async function auth(req, env) {
  const m = (req.headers.get('authorization') || '').match(/^Bearer (.+)$/);
  if (!m) return null;
  const row = await env.DB.prepare('SELECT user_id, expires_at FROM sessions WHERE token_hash = ?').bind(await sha256b64(m[1])).first();
  if (!row || row.expires_at < Date.now()) return null;
  return row.user_id;
}

export default {
  async fetch(req, env) {
    const h = cors(req, env);
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: h });
    const path = new URL(req.url).pathname.replace(/\/+$/, '') || '/';
    const ip = req.headers.get('cf-connecting-ip') || 'unknown';
    try {
      if (req.method === 'GET' && (path === '/config' || path === '/')) {
        return json({ app: 'Dália accounts', telegramBot: env.TELEGRAM_BOT || '', googleClientId: env.GOOGLE_CLIENT_ID || '' }, 200, { ...h, 'cache-control': 'max-age=300' });
      }

      if (req.method === 'POST' && path.startsWith('/auth/') && path !== '/auth/logout') {
        if (!(await rateLimit(env, 'ip:' + ip, 30, 15 * 60_000))) return json({ error: 'Слишком много попыток. Подождите 15 минут.' }, 429, h);
        const body = await req.json().catch(() => ({}));
        let provider = '', ident = null;
        if (path === '/auth/telegram') { provider = 'telegram'; ident = await verifyTelegramWidget(body, env.TELEGRAM_BOT_TOKEN); }
        else if (path === '/auth/telegram-webapp') { provider = 'telegram'; ident = await verifyTelegramWebApp(body.initData, env.TELEGRAM_BOT_TOKEN); }
        else if (path === '/auth/google') { provider = 'google'; ident = await verifyGoogle(body.credential, env.GOOGLE_CLIENT_ID); }
        else return json({ error: 'Не найдено.' }, 404, h);
        if (!ident) return json({ error: 'Не удалось подтвердить вход. Попробуйте ещё раз.' }, 401, h);
        const id = await userFor(env, provider, ident);
        return json({ token: await newSession(env, id), name: ident.name, provider }, 200, h);
      }

      const userId = await auth(req, env);
      if (!userId) return json({ error: 'Нужно войти заново.' }, 401, h);

      if (req.method === 'POST' && path === '/auth/logout') {
        const m = (req.headers.get('authorization') || '').match(/^Bearer (.+)$/);
        await env.DB.prepare('DELETE FROM sessions WHERE token_hash = ?').bind(await sha256b64(m[1])).run();
        return json({ ok: true }, 200, h);
      }
      if (req.method === 'GET' && path === '/progress') {
        const row = await env.DB.prepare('SELECT data, saved_at FROM progress WHERE user_id = ?').bind(userId).first();
        if (!row) return json({ data: null, savedAt: 0 }, 200, h);
        return json({ data: JSON.parse(row.data), savedAt: row.saved_at }, 200, h);
      }
      if (req.method === 'PUT' && path === '/progress') {
        const text = await req.text();
        if (text.length > MAX_PROGRESS) return json({ error: 'Прогресс слишком большой.' }, 413, h);
        const body = JSON.parse(text);
        const d = body && body.data;
        if (!d || d.v !== 1 || typeof body.savedAt !== 'number') return json({ error: 'Неверный формат прогресса.' }, 400, h);
        await env.DB.prepare('INSERT INTO progress (user_id, data, saved_at, updated_at) VALUES (?, ?, ?, ?) ON CONFLICT(user_id) DO UPDATE SET data = excluded.data, saved_at = excluded.saved_at, updated_at = excluded.updated_at')
          .bind(userId, JSON.stringify(d), body.savedAt, Date.now()).run();
        return json({ ok: true, savedAt: body.savedAt }, 200, h);
      }
      if (req.method === 'DELETE' && path === '/account') {
        await env.DB.batch([
          env.DB.prepare('DELETE FROM progress WHERE user_id = ?').bind(userId),
          env.DB.prepare('DELETE FROM sessions WHERE user_id = ?').bind(userId),
          env.DB.prepare('DELETE FROM users WHERE id = ?').bind(userId),
        ]);
        return json({ ok: true }, 200, h);
      }
      return json({ error: 'Не найдено.' }, 404, h);
    } catch {
      return json({ error: 'Внутренняя ошибка сервера.' }, 500, h);
    }
  },
};
