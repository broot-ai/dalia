// Аккаунт и синхронизация прогресса.
//
// Два способа (провайдера):
//  • «claude» — вход через аккаунт Claude. Работает, когда DALIA открыта как страница Claude:
//    прогресс хранится в личном разделе data/users/<id>/ хранилища страницы. Его не видит даже владелец.
//  • «telegram» / «google» — собственный аккаунт Dália без пароля. Сервер: папка server/ (Cloudflare Worker + D1),
//    адрес — константа ACCOUNTS_API ниже.
//
// Правило слияния: побеждает более позднее сохранение (savedAt). Если на сервере и на устройстве
// разный непустой прогресс, пользователь сам выбирает, какой оставить.
// Токен входа хранится отдельно от прогресса (ключ dalia.account) и никогда не попадает в экспорт.
import { useSyncExternalStore } from 'react';
import { getState, subscribe, applyRemote, hasProgress, type State } from './store';

export type Provider = 'claude' | 'telegram' | 'google';
interface Remote { data: State; savedAt: number }
interface Backend { pull(): Promise<Remote | null>; push(r: Remote): Promise<void>; wipe(): Promise<void> }

export interface CloudStatus {
  ready: boolean;
  claude: { available: boolean; name: string };
  server: { available: boolean; telegramBot: string; googleClientId: string };
  provider: Provider | null;
  account: string;                 // имя в Telegram, Google или Claude
  phase: 'off' | 'syncing' | 'synced' | 'error' | 'conflict';
  message: string;
  lastSync: number;
  conflict: { remoteSavedAt: number } | null;
}

const ACC_KEY = 'dalia.account';
/** Сервер аккаунтов Dália (Cloudflare Worker). */
export const ACCOUNTS_API = 'https://dalia-accounts.SUBDOMAIN.workers.dev';
const API: string = ((import.meta as any).env?.VITE_DALIA_API as string | undefined)?.replace(/\/$/, '') || ACCOUNTS_API;

let st: CloudStatus = {
  ready: false, claude: { available: false, name: '' }, server: { available: false, telegramBot: '', googleClientId: '' },
  provider: null, account: '', phase: 'off', message: '', lastSync: 0, conflict: null,
};
const subs = new Set<() => void>();
const set = (p: Partial<CloudStatus>) => { st = { ...st, ...p }; subs.forEach((f) => f()); };
export const useCloud = () => useSyncExternalStore((cb) => { subs.add(cb); return () => subs.delete(cb); }, () => st, () => st);

function readAcc(): { provider?: Provider; token?: string; name?: string } {
  try { return JSON.parse(localStorage.getItem(ACC_KEY) || '{}'); } catch { return {}; }
}
function writeAcc(a: { provider?: Provider; token?: string; name?: string }) {
  try { localStorage.setItem(ACC_KEY, JSON.stringify(a)); } catch { /* хранилище недоступно */ }
}

// ---------- Провайдер «claude» ----------
let claudeBackend: Backend | null = null;
async function initClaude() {
  const c = (window as any).claude;
  if (!c?.use) return;
  try {
    const [db, user] = await Promise.all([c.use('db'), c.use('user')]);
    if (!db || !user) return;
    const uid = await user.id();
    if (!uid) return;
    let name = '';
    try { name = (await user.me())?.name || ''; } catch { /* имя необязательно */ }
    const ref = db.doc('data/users/' + uid + '/progress');
    claudeBackend = {
      async pull() {
        const snap = await ref.get();
        if (!snap.exists) return null;
        const d = snap.data() as { json?: string; savedAt?: number };
        if (!d?.json) return null;
        return { data: JSON.parse(d.json), savedAt: Number(d.savedAt) || 0 };
      },
      async push(r) {
        const json = JSON.stringify(r.data);
        if (json.length > 240_000) throw new Error('Прогресс слишком большой для хранилища (250 КБ).');
        await ref.set({ json, savedAt: r.savedAt, app: 'DALIA', v: 1 });
      },
      async wipe() { await ref.delete(); },
    };
    set({ claude: { available: true, name } });
  } catch { /* недоступно в этом окне */ }
}

// ---------- Сервер Dália (Telegram / Google) ----------
async function api(path: string, init: RequestInit = {}, token?: string) {
  const res = await fetch(API + path, {
    ...init,
    headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}), ...(init.headers || {}) },
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) throw Object.assign(new Error(body.error || 'Ошибка сервера (' + res.status + ')'), { status: res.status });
  return body;
}
function serverBackend(token: string): Backend {
  return {
    async pull() {
      try { const b = await api('/progress', {}, token); return b.data ? { data: b.data, savedAt: b.savedAt } : null; }
      catch (e: any) { if (e.status === 404) return null; throw e; }
    },
    async push(r) { const body = JSON.stringify(r); await api('/progress', { method: 'PUT', body, keepalive: body.length < 60_000 }, token); },
    async wipe() { await api('/account', { method: 'DELETE' }, token); },
  };
}

// ---------- Синхронизация ----------
// base — версия (savedAt), на которой устройство и аккаунт последний раз совпадали.
let backend: Backend | null = null;
let timer: any = null;
let pushing = false;
const BASE_KEY = 'dalia.syncBase';
const getBase = () => { try { return Number(localStorage.getItem(BASE_KEY) || 0); } catch { return 0; } };
const setBase = (v: number) => { try { localStorage.setItem(BASE_KEY, String(v)); } catch {} };

function scheduledPush() {
  if (!backend || st.phase === 'conflict') return;
  clearTimeout(timer);
  // Не чаще раза в 20 секунд: бережём бесплатный лимит записей базы. При закрытии вкладки — сразу.
  timer = setTimeout(pushNow, 20_000);
}
async function pushNow() {
  if (!backend || pushing || st.phase === 'conflict') return;
  const s = getState();
  if (s.savedAt === getBase() && st.phase === 'synced') return;
  pushing = true;
  set({ phase: 'syncing' });
  try {
    await backend.push({ data: s, savedAt: s.savedAt });
    setBase(s.savedAt);
    set({ phase: 'synced', lastSync: Date.now(), message: '' });
  } catch (e: any) {
    set({ phase: 'error', message: e?.message || 'Не удалось сохранить в аккаунт. Повторим при следующем изменении.' });
  } finally {
    pushing = false;
    if (getState().savedAt !== getBase() && st.phase === 'synced') scheduledPush();
  }
}
function pulled(r: Remote, message: string) {
  applyRemote(r.data);
  setBase(getState().savedAt);
  set({ phase: 'synced', lastSync: Date.now(), message });
}

/** Сверка после входа или запуска (трёхсторонняя: устройство, аккаунт, общая версия base). */
async function reconcile() {
  if (!backend) return;
  set({ phase: 'syncing', message: '' });
  try {
    const remote = await backend.pull();
    const local = getState();
    const base = getBase();
    if (!remote || !hasProgress(remote.data)) return void (await forcePush());
    if (!hasProgress(local)) return pulled(remote, 'Прогресс загружен из аккаунта.');
    if (remote.savedAt === local.savedAt) { setBase(local.savedAt); return set({ phase: 'synced', lastSync: Date.now() }); }
    const localChanged = local.savedAt !== base;
    const remoteChanged = remote.savedAt !== base;
    if (base && remoteChanged && !localChanged) return pulled(remote, 'Прогресс обновлён из аккаунта (занимались на другом устройстве).');
    if (base && localChanged && !remoteChanged) return void (await forcePush());
    set({ phase: 'conflict', conflict: { remoteSavedAt: remote.savedAt } });
  } catch (e: any) {
    set({ phase: 'error', message: e?.message || 'Аккаунт сейчас недоступен. Прогресс сохраняется на устройстве.' });
  }
}
async function forcePush() { set({ phase: 'syncing' }); setBase(-1); await pushNow(); }

export async function resolveConflict(keep: 'remote' | 'local') {
  if (!backend) return;
  set({ conflict: null, phase: 'syncing' });
  try {
    if (keep === 'remote') { const r = await backend.pull(); if (r) return pulled(r, 'Загружен прогресс из аккаунта.'); }
    await forcePush();
  } catch (e: any) { set({ phase: 'error', message: e?.message || 'Ошибка синхронизации.' }); }
}

function activate(provider: Provider, b: Backend, account: string) {
  backend = b;
  set({ provider, account });
  void reconcile();
}

export async function connectClaude() {
  if (!claudeBackend) return;
  writeAcc({ provider: 'claude' });
  activate('claude', claudeBackend, st.claude.name || 'аккаунт Claude');
}

async function finishLogin(provider: Provider, b: { token: string; name: string }) {
  writeAcc({ provider, token: b.token, name: b.name });
  activate(provider, serverBackend(b.token), b.name);
}
/** Данные Telegram Login Widget → вход. */
export async function loginTelegram(user: Record<string, unknown>) {
  await finishLogin('telegram', await api('/auth/telegram', { method: 'POST', body: JSON.stringify(user) }));
}
/** Telegram Mini App: вход по initData без нажатий. */
export async function loginTelegramWebApp(initData: string) {
  await finishLogin('telegram', await api('/auth/telegram-webapp', { method: 'POST', body: JSON.stringify({ initData }) }));
}
/** Google: ID-токен из кнопки «Войти через Google» → вход. */
export async function loginGoogle(credential: string) {
  await finishLogin('google', await api('/auth/google', { method: 'POST', body: JSON.stringify({ credential }) }));
}

export async function signOut() {
  const acc = readAcc();
  if ((acc.provider === 'telegram' || acc.provider === 'google') && acc.token) { try { await api('/auth/logout', { method: 'POST' }, acc.token); } catch {} }
  writeAcc({});
  backend = null;
  setBase(0);
  set({ provider: null, account: '', phase: 'off', message: 'Вы вышли. Прогресс остался на этом устройстве.', conflict: null, lastSync: 0 });
}

export async function deleteRemote() {
  if (!backend) return;
  await backend.wipe();
  await signOut();
  set({ message: 'Данные удалены из аккаунта. На этом устройстве прогресс сохранён.' });
}

/** Запуск: определить доступные способы и восстановить вход. */
async function initServer() {
  if (!API || API.includes('SUBDOMAIN')) return;
  try {
    const c = await api('/config');
    set({ server: { available: !!(c.telegramBot || c.googleClientId), telegramBot: c.telegramBot || '', googleClientId: c.googleClientId || '' } });
  } catch { /* сервер недоступен — работаем на устройстве */ }
}

export async function startCloud() {
  await Promise.all([initClaude(), initServer()]);
  const acc = readAcc();
  set({ ready: true });
  if (acc.provider === 'claude' && claudeBackend) activate('claude', claudeBackend, st.claude.name || 'аккаунт Claude');
  else if ((acc.provider === 'telegram' || acc.provider === 'google') && acc.token) activate(acc.provider, serverBackend(acc.token), acc.name || '');
  subscribe(scheduledPush);
  // Сохранить в аккаунт сразу, когда вкладку сворачивают или закрывают.
  const flush = () => { if (backend && getState().savedAt !== getBase()) { clearTimeout(timer); void pushNow(); } };
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden') flush(); });
  window.addEventListener('pagehide', flush);
  // Telegram Mini App: вход без нажатий.
  const tg = (window as any).Telegram?.WebApp;
  if (!st.provider && tg?.initData && st.server.telegramBot) { try { await loginTelegramWebApp(tg.initData); } catch { /* покажем обычную кнопку */ } }
}
