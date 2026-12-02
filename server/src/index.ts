// DALIA — сервер аккаунтов (Cloudflare Worker + D1).
// Эндпоинты:
//   POST   /auth/register  {email, password}      → {token, email}
//   POST   /auth/login     {email, password}      → {token, email}
//   POST   /auth/logout    (Bearer)               → {ok}
//   GET    /progress       (Bearer)               → {data, savedAt} (data: null, если прогресса ещё нет)
//   PUT    /progress       (Bearer) {data, savedAt} → {ok, savedAt}
//   DELETE /account        (Bearer)               → {ok}
// Безопасность: пароли — PBKDF2-SHA256 (100 000 итераций) с солью; сессии — случайный токен,
// в базе хранится только его SHA-256; ограничение попыток входа; CORS только для ALLOWED_ORIGINS.

export interface Env {
  DB: D1Database;
  ALLOWED_ORIGINS: string; // через запятую, например "https://dalia.vercel.app,http://localhost:5173"
}
// Минимальные типы D1, чтобы не тянуть зависимости.
interface D1Database { prepare(q: string): D1Stmt; batch(s: D1Stmt[]): Promise<unknown> }
interface D1Stmt { bind(...v: unknown[]): D1Stmt; first<T = any>(): Promise<T | null>; run(): Promise<unknown> }

const ITER = 100_000;
const SESSION_DAYS = 180;
const MAX_PROGRESS = 512 * 1024;
const enc = new TextEncoder();
const b64 = (b: ArrayBuffer | Uint8Array) => btoa(String.fromCharCode(...new Uint8Array(b instanceof Uint8Array ? b : new Uint8Array(b))));
const rand = (n: number) => crypto.getRandomValues(new Uint8Array(n));
const sha256 = async (s: string) => b64(await crypto.subtle.digest('SHA-256', enc.encode(s)));

async function pbkdf2(password: string, salt: Uint8Array, iterations: number) {
  const key = await crypto.subtle.importKey('raw', enc.encode(password), 'PBKDF2', false, ['deriveBits']);
  return b64(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations }, key, 256));
}
function safeEqual(a: string, b: string) {
  if (a.length !== b.length) return false;
  let r = 0;
  for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return r === 0;
}

function cors(req: Request, env: Env) {
  const origin = req.headers.get('origin') || '';
  const allowed = (env.ALLOWED_ORIGINS || '').split(',').map((s) => s.trim()).filter(Boolean);
  const ok = allowed.includes(origin);
  return {
    ...(ok ? { 'access-control-allow-origin': origin, vary: 'origin' } : {}),
    'access-control-allow-methods': 'GET,POST,PUT,DELETE,OPTIONS',
    'access-control-allow-headers': 'content-type,authorization',
    'access-control-max-age': '86400',
  };
}
const json = (body: unknown, status: number, h: Record<string, string>) =>
  new Response(JSON.stringify(body), { status, headers: { 'content-type': 'application/json; charset=utf-8', ...h } });

/** Не больше `limit` попыток за `windowMs` для ключа. */
async function rateLimit(env: Env, key: string, limit: number, windowMs: number) {
  const now = Date.now();
  const row = await env.DB.prepare('SELECT count, window_start FROM attempts WHERE key = ?').bind(key).first<{ count: number; window_start: number }>();
  if (!row || now - row.window_start > windowMs) {
    await env.DB.prepare('INSERT OR REPLACE INTO attempts (key, count, window_start) VALUES (?, 1, ?)').bind(key, now).run();
    return true;
  }
  if (row.count >= limit) return false;
  await env.DB.prepare('UPDATE attempts SET count = count + 1 WHERE key = ?').bind(key).run();
  return true;
}

async function newSession(env: Env, userId: string) {
  const token = b64(rand(32)).replace(/[+/=]/g, (c) => ({ '+': '-', '/': '_', '=': '' }[c]!));
  const now = Date.now();
  await env.DB.prepare('INSERT INTO sessions (token_hash, user_id, created_at, expires_at) VALUES (?, ?, ?, ?)')
    .bind(await sha256(token), userId, now, now + SESSION_DAYS * 86_400_000).run();
  return token;
}
async function auth(req: Request, env: Env): Promise<string | null> {
  const m = (req.headers.get('authorization') || '').match(/^Bearer (.+)$/);
  if (!m) return null;
  const row = await env.DB.prepare('SELECT user_id, expires_at FROM sessions WHERE token_hash = ?').bind(await sha256(m[1])).first<{ user_id: string; expires_at: number }>();
  if (!row || row.expires_at < Date.now()) return null;
  return row.user_id;
}

export default {
  async fetch(req: Request, env: Env): Promise<Response> {
    const h = cors(req, env);
    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: h });
    const url = new URL(req.url);
    const path = url.pathname.replace(/\/+$/, '');
    const ip = req.headers.get('cf-connecting-ip') || 'unknown';
    try {
      if (req.method === 'POST' && (path === '/auth/register' || path === '/auth/login')) {
        const body = (await req.json().catch(() => ({}))) as { email?: string; password?: string };
        const email = String(body.email || '').trim().toLowerCase();
        const password = String(body.password || '');
        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email) || email.length > 254) return json({ error: 'Некорректный email.' }, 400, h);
        if (password.length < 8 || password.length > 256) return json({ error: 'Пароль должен быть от 8 до 256 символов.' }, 400, h);
        if (!(await rateLimit(env, 'ip:' + ip, 30, 15 * 60_000))) return json({ error: 'Слишком много попыток. Подождите 15 минут.' }, 429, h);

        if (path === '/auth/register') {
          const exists = await env.DB.prepare('SELECT id FROM users WHERE email = ?').bind(email).first();
          if (exists) return json({ error: 'Аккаунт с таким email уже есть. Войдите.' }, 409, h);
          const salt = rand(16);
          const id = crypto.randomUUID();
          await env.DB.prepare('INSERT INTO users (id, email, pass_hash, pass_salt, iterations, created_at) VALUES (?, ?, ?, ?, ?, ?)')
            .bind(id, email, await pbkdf2(password, salt, ITER), b64(salt), ITER, Date.now()).run();
          return json({ token: await newSession(env, id), email }, 201, h);
        }

        if (!(await rateLimit(env, 'login:' + email, 10, 15 * 60_000))) return json({ error: 'Слишком много попыток входа. Подождите 15 минут.' }, 429, h);
        const u = await env.DB.prepare('SELECT id, pass_hash, pass_salt, iterations FROM users WHERE email = ?').bind(email)
          .first<{ id: string; pass_hash: string; pass_salt: string; iterations: number }>();
        // Одинаковый ответ и одинаковая работа для «нет такого email» и «неверный пароль».
        const salt = u ? Uint8Array.from(atob(u.pass_salt), (c) => c.charCodeAt(0)) : rand(16);
        const hash = await pbkdf2(password, salt, u?.iterations || ITER);
        if (!u || !safeEqual(hash, u.pass_hash)) return json({ error: 'Неверный email или пароль.' }, 401, h);
        return json({ token: await newSession(env, u.id), email }, 200, h);
      }

      const userId = await auth(req, env);
      if (!userId) return json({ error: 'Нужно войти заново.' }, 401, h);

      if (req.method === 'POST' && path === '/auth/logout') {
        const m = (req.headers.get('authorization') || '').match(/^Bearer (.+)$/)!;
        await env.DB.prepare('DELETE FROM sessions WHERE token_hash = ?').bind(await sha256(m[1])).run();
        return json({ ok: true }, 200, h);
      }
      if (req.method === 'GET' && path === '/progress') {
        const row = await env.DB.prepare('SELECT data, saved_at FROM progress WHERE user_id = ?').bind(userId).first<{ data: string; saved_at: number }>();
        if (!row) return json({ data: null, savedAt: 0 }, 200, h);
        return json({ data: JSON.parse(row.data), savedAt: row.saved_at }, 200, h);
      }
      if (req.method === 'PUT' && path === '/progress') {
        const text = await req.text();
        if (text.length > MAX_PROGRESS) return json({ error: 'Прогресс слишком большой.' }, 413, h);
        const body = JSON.parse(text) as { data?: unknown; savedAt?: number };
        const d = body.data as { v?: number } | undefined;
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
