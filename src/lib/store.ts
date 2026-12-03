// Progress Engine: локальный профиль без регистрации.
// Хранится в localStorage (ключ dalia.v1). Объём — десятки килобайт, этого хватает.
// Экспорт/импорт — JSON-файл. Регистрация не нужна.
import { useSyncExternalStore } from 'react';
import { review, SrsItem } from './srs';
import type { TranslitMode } from './arabic';

export interface Settings {
  theme: 'system' | 'light' | 'dark' | 'sepia';
  lang: 'ru' | 'en';
  translit: TranslitMode;
  arScale: number;
  dailyGoal: number; // XP в день
  rate: number;      // скорость учебной озвучки
  voiceURI: string | null;
  uiSounds: boolean;
  showTranslation: boolean;
  reduceMotion: boolean;
  reciter: string;   // чтец Корана (id из reciters.json)
  ayahRepeat: number; // сколько раз повторять аят
  rangeRepeat: number; // сколько раз повторять выбранный диапазон
  quranRate: number;  // скорость чтеца
  autoNext: boolean;  // после суры — следующая
}
export interface LessonProgress { done: boolean; best: number; attempts: number; completedAt?: number }
export interface Mistake { key: string; at: number; lessonId?: string; label: string }
export interface State {
  v: 1;
  createdAt: number;
  name: string;
  settings: Settings;
  lessons: Record<string, LessonProgress>;
  srs: Record<string, SrsItem>;
  favorites: string[];
  mistakes: Mistake[];
  xp: number;
  days: Record<string, { xp: number; seconds: number }>;
  history: { lessonId: string; at: number; score: number }[];
  bookmarks: string[];      // «сура:аят»
  favAyat: string[];
  lastRead: { s: number; a: number; at: number } | null;
  /** Где ученик остановился внутри урока (чтобы продолжить с того же шага). */
  lessonPos: { id: string; step: number; total: number; at: number } | null;
  savedAt: number;          // время последнего изменения (для синхронизации)
}

const KEY = 'dalia.v1';
export const defaultSettings: Settings = {
  theme: 'system', lang: 'ru', translit: 'ru', arScale: 1, dailyGoal: 30, rate: 0.8,
  voiceURI: null, uiSounds: false, showTranslation: true, reduceMotion: false,
  reciter: 'ar.alafasy', ayahRepeat: 1, rangeRepeat: 1, quranRate: 1, autoNext: false,
};
const fresh = (): State => ({
  v: 1, createdAt: Date.now(), name: '', settings: { ...defaultSettings }, lessons: {}, srs: {},
  favorites: [], mistakes: [], xp: 0, days: {}, history: [], bookmarks: [], favAyat: [], lastRead: null, lessonPos: null, savedAt: 0,
});

function load(): State {
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return fresh();
    return migrate(JSON.parse(raw));
  } catch {
    return fresh();
  }
}
function migrate(s: any): State {
  const base = fresh();
  if (!s || typeof s !== 'object') return base;
  return { ...base, ...s, settings: { ...base.settings, ...(s.settings || {}) } };
}

// В песочнице (изолированный iframe) даже обращение к localStorage выбрасывает ошибку —
// тогда прогресс живёт только в памяти текущей вкладки.
let state: State = (() => { try { return load(); } catch { return fresh(); } })();
const subs = new Set<() => void>();
let saveTimer: any = null;

function writeNow() {
  clearTimeout(saveTimer); saveTimer = null;
  try { localStorage.setItem(KEY, JSON.stringify(state)); } catch { /* хранилище недоступно (приватный режим) */ }
}
function persist() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(writeNow, 150);
}
if (typeof window !== 'undefined') {
  // Защита от потери данных: при закрытии/сворачивании вкладки сохраняем сразу, без задержки.
  window.addEventListener('pagehide', () => { if (saveTimer) writeNow(); });
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'hidden' && saveTimer) writeNow(); });
  // Две вкладки Dália: берём более свежий прогресс из другой вкладки, а не затираем его своим.
  window.addEventListener('storage', (e) => {
    if (e.key !== KEY || !e.newValue) return;
    try {
      const other = migrate(JSON.parse(e.newValue));
      if ((other.savedAt || 0) > (state.savedAt || 0)) { state = other; subs.forEach((f) => f()); }
    } catch { /* повреждённые данные другой вкладки игнорируем */ }
  });
}
export function setState(fn: (s: State) => State, opts: { remote?: boolean } = {}) {
  const next = fn(state);
  state = opts.remote ? next : { ...next, savedAt: Date.now() };
  persist();
  subs.forEach((f) => f());
}
/** Подписка на любые изменения (для синхронизации с аккаунтом). */
export function subscribe(fn: () => void) { subs.add(fn); return () => { subs.delete(fn); }; }
/** Применить прогресс, пришедший из аккаунта (без изменения времени сохранения). */
export function applyRemote(data: unknown): boolean {
  const d = data as State;
  if (!d || d.v !== 1 || typeof d.lessons !== 'object') return false;
  setState(() => migrate(d), { remote: true });
  return true;
}
/** Есть ли в прогрессе что-то кроме настроек по умолчанию. */
export const hasProgress = (s: State) => s.xp > 0 || Object.keys(s.lessons).length > 0 || Object.keys(s.srs).length > 0;
export const getState = () => state;
export function useStore<T>(sel: (s: State) => T): T {
  return useSyncExternalStore((cb) => { subs.add(cb); return () => subs.delete(cb); }, () => sel(state), () => sel(state));
}

export const today = (d = new Date()) => `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;

// ---------- Действия ----------
export function addXp(n: number) {
  const t = today();
  setState((s) => ({ ...s, xp: s.xp + n, days: { ...s.days, [t]: { xp: (s.days[t]?.xp || 0) + n, seconds: s.days[t]?.seconds || 0 } } }));
}
export function addTime(seconds: number) {
  const t = today();
  setState((s) => ({ ...s, days: { ...s.days, [t]: { xp: s.days[t]?.xp || 0, seconds: (s.days[t]?.seconds || 0) + seconds } } }));
}
export function grade(key: string, q: number, label?: string, lessonId?: string) {
  setState((s) => {
    const srs = { ...s.srs, [key]: review(s.srs[key], q) };
    let mistakes = s.mistakes;
    if (q < 3 && label) mistakes = [{ key, at: Date.now(), lessonId, label }, ...s.mistakes.filter((m) => m.key !== key)].slice(0, 200);
    if (q >= 4) mistakes = mistakes.filter((m) => m.key !== key || Date.now() - m.at < 60_000);
    return { ...s, srs, mistakes };
  });
}
export function setLessonPos(id: string, step: number, total: number) {
  setState((s) => ({ ...s, lessonPos: step > 0 ? { id, step, total, at: Date.now() } : s.lessonPos?.id === id ? null : s.lessonPos }));
}
export function completeLesson(lessonId: string, score: number) {
  setState((s) => {
    const prev = s.lessons[lessonId] || { done: false, best: 0, attempts: 0 };
    return {
      ...s,
      lessons: { ...s.lessons, [lessonId]: { done: true, best: Math.max(prev.best, score), attempts: prev.attempts + 1, completedAt: Date.now() } },
      history: [{ lessonId, at: Date.now(), score }, ...s.history].slice(0, 50),
      lessonPos: s.lessonPos?.id === lessonId ? null : s.lessonPos,
    };
  });
}
export function setSettings(p: Partial<Settings>) {
  setState((s) => ({ ...s, settings: { ...s.settings, ...p } }));
}
export function toggleFavorite(id: string) {
  setState((s) => ({ ...s, favorites: s.favorites.includes(id) ? s.favorites.filter((x) => x !== id) : [id, ...s.favorites] }));
}
export function setName(name: string) { setState((s) => ({ ...s, name })); }

export function streak(s: State): number {
  let n = 0;
  const d = new Date();
  if (!s.days[today(d)]?.xp) d.setDate(d.getDate() - 1); // серия не сгорает, пока сегодня не закончился
  while (s.days[today(d)]?.xp) { n++; d.setDate(d.getDate() - 1); }
  return n;
}

export function exportData(): string {
  return JSON.stringify({ app: 'DALIA', exportedAt: new Date().toISOString(), data: state }, null, 2);
}
export function importData(json: string): { ok: boolean; error?: string } {
  try {
    const parsed = JSON.parse(json);
    const data = parsed?.app === 'DALIA' || parsed?.app === 'Dália' ? parsed.data : parsed;
    if (!data || data.v !== 1 || typeof data.lessons !== 'object') return { ok: false, error: 'Файл не похож на резервную копию Dália.' };
    setState(() => migrate(data));
    return { ok: true };
  } catch {
    return { ok: false, error: 'Не удалось прочитать файл.' };
  }
}
export function resetAll() {
  setState(() => fresh());
  try { localStorage.removeItem(KEY); } catch {}
}

export function toggleBookmark(ref: string) {
  setState((s) => ({ ...s, bookmarks: s.bookmarks.includes(ref) ? s.bookmarks.filter((x) => x !== ref) : [ref, ...s.bookmarks] }));
}
export function toggleFavAyah(ref: string) {
  setState((s) => ({ ...s, favAyat: s.favAyat.includes(ref) ? s.favAyat.filter((x) => x !== ref) : [ref, ...s.favAyat] }));
}
export function setLastRead(sura: number, a: number) {
  setState((s) => ({ ...s, lastRead: { s: sura, a, at: Date.now() } }));
}
