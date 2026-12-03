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
//   POST   /auth/bot/start                         → {nonce, secret, link, expiresIn}   (вход через бота, Telegram Bot API)
//   POST   /auth/bot/poll  {nonce, secret}         → {status: 'pending'|'ok', token?, name?}
//   POST   /tg/webhook     (только Telegram, с секретным заголовком) — сообщения боту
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



// ---------- Вход через бота (Telegram Bot API) ----------
// Приложение получает одноразовый nonce и секрет, открывает t.me/<бот>?start=login_<nonce>.
// Бот спрашивает «Войти в Dália?»; после нажатия «Да» приложение по секрету получает сессию.
// Секрет знает только приложение, поэтому чужая ссылка не даст войти в ваш аккаунт.
const BOT_LOGIN_TTL = 10 * 60_000;
let schemaReady = false;
async function ensureBotSchema(env) {
  if (schemaReady) return;
  await env.DB.prepare('CREATE TABLE IF NOT EXISTS bot_logins (nonce TEXT PRIMARY KEY, secret_hash TEXT NOT NULL, created_at INTEGER NOT NULL, tg_id TEXT, tg_name TEXT, confirmed_at INTEGER, used INTEGER NOT NULL DEFAULT 0)').run();
  schemaReady = true;
}
const randId = (n) => b64(crypto.getRandomValues(new Uint8Array(n))).replace(/[+/=]/g, (c) => ({ '+': '-', '/': '_', '=': '' })[c]);
async function webhookSecret(token) { return hex(await hmac(enc.encode(token), 'dalia-webhook')).slice(0, 48); }
async function tg(env, method, body, fetchImpl = fetch) {
  const r = await fetchImpl(`https://api.telegram.org/bot${env.TELEGRAM_BOT_TOKEN}/${method}`, {
    method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(body),
  });
  return r.json().catch(() => ({ ok: false }));
}
let webhookChecked = false;
/** Подключить вебхук бота к этому серверу (один раз; повторно — только если адрес другой). */
async function ensureWebhook(env, origin, fetchImpl = fetch) {
  if (webhookChecked || !env.TELEGRAM_BOT_TOKEN) return;
  const url = origin + '/tg/webhook';
  const info = await tg(env, 'getWebhookInfo', {}, fetchImpl);
  if (!info.ok || info.result?.url !== url) {
    await tg(env, 'setWebhook', { url, secret_token: await webhookSecret(env.TELEGRAM_BOT_TOKEN), allowed_updates: ['message', 'callback_query'] }, fetchImpl);
  }
  webhookChecked = true;
}
const tgName = (u) => [u.first_name, u.last_name].filter(Boolean).join(' ') || u.username || 'Telegram';
const SITE = 'https://broot-ai.github.io/dalia/';

async function botUpdate(env, upd, fetchImpl = fetch) {
  const msg = upd.message;
  if (msg && typeof msg.text === 'string' && msg.chat?.type === 'private') {
    const m = msg.text.match(/^\/start(?:@\w+)?\s+login_([A-Za-z0-9_-]{16,64})$/);
    if (m) {
      const row = await env.DB.prepare('SELECT created_at, used, confirmed_at FROM bot_logins WHERE nonce = ?').bind(m[1]).first();
      if (!row || row.used || Date.now() - row.created_at > BOT_LOGIN_TTL) {
        await tg(env, 'sendMessage', { chat_id: msg.chat.id, text: 'Ссылка для входа устарела. Нажмите «Войти через Telegram» в приложении ещё раз.' }, fetchImpl);
        return;
      }
      await tg(env, 'sendMessage', {
        chat_id: msg.chat.id,
        text: 'Войти в Dália под этим аккаунтом Telegram?\n\nПрогресс будет сохраняться в аккаунте и открываться на других устройствах. Если вы не нажимали «Войти» в приложении — просто проигнорируйте это сообщение.',
        reply_markup: { inline_keyboard: [[{ text: '✅ Да, войти', callback_data: 'ok:' + m[1] }, { text: 'Отмена', callback_data: 'no:' + m[1] }]] },
      }, fetchImpl);
      return;
    }
    if (/^\/start\b/.test(msg.text)) {
      await tg(env, 'sendMessage', {
        chat_id: msg.chat.id,
        text: 'Ас-саляму алейкум! Это бот Dália — бесплатной платформы для изучения арабского языка.\n\nЧерез меня вы входите в аккаунт, чтобы прогресс сохранялся на всех устройствах.',
        reply_markup: { inline_keyboard: [[{ text: 'Открыть Dália', url: SITE }]] },
      }, fetchImpl);
    }
    return;
  }
  const cq = upd.callback_query;
  if (cq && typeof cq.data === 'string') {
    const m = cq.data.match(/^(ok|no):([A-Za-z0-9_-]{16,64})$/);
    if (!m) return;
    const row = await env.DB.prepare('SELECT created_at, used FROM bot_logins WHERE nonce = ?').bind(m[2]).first();
    const alive = row && !row.used && Date.now() - row.created_at <= BOT_LOGIN_TTL;
    let text;
    if (!alive) text = 'Ссылка для входа устарела. Начните вход в приложении заново.';
    else if (m[1] === 'no') {
      await env.DB.prepare('UPDATE bot_logins SET used = 1 WHERE nonce = ?').bind(m[2]).run();
      text = 'Вход отменён.';
    } else {
      await env.DB.prepare('UPDATE bot_logins SET tg_id = ?, tg_name = ?, confirmed_at = ? WHERE nonce = ? AND used = 0')
        .bind(String(cq.from.id), tgName(cq.from).slice(0, 80), Date.now(), m[2]).run();
      text = '✅ Готово! Вернитесь в приложение Dália — вход выполнен.';
    }
    await tg(env, 'answerCallbackQuery', { callback_query_id: cq.id }, fetchImpl);
    if (cq.message) await tg(env, 'editMessageText', { chat_id: cq.message.chat.id, message_id: cq.message.message_id, text }, fetchImpl);
  }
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

export const _test = { botUpdate, webhookSecret, ensureWebhook };

export default {
  async fetch(req, env) {
    const h = cors(req, env);
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: h });
    const path = new URL(req.url).pathname.replace(/\/+$/, '') || '/';
    const ip = req.headers.get('cf-connecting-ip') || 'unknown';
    try {
      if (req.method === 'GET' && (path === '/config' || path === '/')) {
        return json({ app: 'Dália accounts', telegramBot: env.TELEGRAM_BOT || '', googleClientId: env.GOOGLE_CLIENT_ID || '', botLogin: !!(env.TELEGRAM_BOT && env.TELEGRAM_BOT_TOKEN) }, 200, { ...h, 'cache-control': 'max-age=300' });
      }

      if (req.method === 'POST' && path === '/tg/webhook') {
        const want = env.TELEGRAM_BOT_TOKEN ? await webhookSecret(env.TELEGRAM_BOT_TOKEN) : '';
        if (!want || !safeEqual(req.headers.get('x-telegram-bot-api-secret-token') || '', want)) return json({ error: 'forbidden' }, 403, h);
        await ensureBotSchema(env);
        await botUpdate(env, await req.json().catch(() => ({})), env.FETCH || fetch);
        return json({ ok: true }, 200, h);
      }
      if (req.method === 'POST' && path === '/auth/bot/start') {
        if (!env.TELEGRAM_BOT || !env.TELEGRAM_BOT_TOKEN) return json({ error: 'Вход через бота не настроен.' }, 404, h);
        if (!(await rateLimit(env, 'ip:' + ip, 30, 15 * 60_000))) return json({ error: 'Слишком много попыток. Подождите 15 минут.' }, 429, h);
        await ensureBotSchema(env);
        await ensureWebhook(env, new URL(req.url).origin, env.FETCH || fetch);
        const nonce = randId(18), secret = randId(32);
        await env.DB.prepare('DELETE FROM bot_logins WHERE created_at < ?').bind(Date.now() - 24 * 3600_000).run();
        await env.DB.prepare('INSERT INTO bot_logins (nonce, secret_hash, created_at) VALUES (?, ?, ?)').bind(nonce, await sha256b64(secret), Date.now()).run();
        return json({ nonce, secret, bot: env.TELEGRAM_BOT, link: `https://t.me/${env.TELEGRAM_BOT}?start=login_${nonce}`, expiresIn: BOT_LOGIN_TTL / 1000 }, 200, h);
      }
      if (req.method === 'POST' && path === '/auth/bot/poll') {
        await ensureBotSchema(env);
        const body = await req.json().catch(() => ({}));
        if (typeof body.nonce !== 'string' || typeof body.secret !== 'string') return json({ error: 'Неверный запрос.' }, 400, h);
        const row = await env.DB.prepare('SELECT secret_hash, created_at, tg_id, tg_name, confirmed_at, used FROM bot_logins WHERE nonce = ?').bind(body.nonce).first();
        if (!row || !safeEqual(row.secret_hash, await sha256b64(body.secret))) return json({ error: 'Вход не найден.' }, 404, h);
        if (row.used) return json({ status: 'expired' }, 200, h);
        if (Date.now() - row.created_at > BOT_LOGIN_TTL) return json({ status: 'expired' }, 200, h);
        if (!row.confirmed_at || !row.tg_id) return json({ status: 'pending' }, 200, h);
        const upd = await env.DB.prepare('UPDATE bot_logins SET used = 1 WHERE nonce = ? AND used = 0').bind(body.nonce).run();
        if (upd.meta && upd.meta.changes === 0) return json({ status: 'expired' }, 200, h);
        const id = await userFor(env, 'telegram', { subject: row.tg_id, name: row.tg_name || 'Telegram' });
        return json({ status: 'ok', token: await newSession(env, id), name: row.tg_name, provider: 'telegram' }, 200, h);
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
