// Плеер чтецов Корана (по мотивам Tarteel).
//  • Только настоящие записи чтецов (cdn.islamic.network). Синтез речи для аятов не используется никогда.
//  • Чтецы «по аятам»: аят за аятом, подсветка, повтор аята N раз, повтор диапазона «с … по …»,
//    скорость, автопереход к следующей суре, предзагрузка следующего аята (почти без пауз).
//  • Чтецы «по сурам»: один файл на суру, без подсветки аятов.
//  • Перед первым аятом (кроме сур 1 и 9) звучит басмала — запись аята 1:1 того же чтеца.
//  • Управление с экрана блокировки телефона (Media Session API), если браузер поддерживает.
//  • Если запись не проигрывается — честно сообщаем и даём прямую ссылку.
import { useSyncExternalStore } from 'react';
import recitersJson from '../data/reciters.json';
import { quran, suraTitle } from './content';
import { stop as stopSpeech, onPlayStopOthers } from './audio';

export interface Reciter { id: string; ru: string; ar: string; style: string; mode: 'ayah' | 'surah'; kbps: number }
export const reciters = recitersJson.reciters as Reciter[];
export const recitersInfo = recitersJson;
export const reciterById = (id: string | null | undefined): Reciter =>
  reciters.find((r) => r.id === id) || reciters.find((r) => r.id === recitersJson.default)!;

const CDN = 'https://cdn.islamic.network/quran';

/** Сквозной номер аята (1…6236) по номеру суры и аята. */
const offsets: number[] = (() => {
  const o: number[] = [0];
  for (let i = 0; i < quran.list.length; i++) o.push(o[i] + quran.list[i][3]);
  return o;
})();
export const ayahCount = (sura: number) => quran.list[sura - 1]?.[3] ?? 0;
export function globalAyah(sura: number, ayah: number): number {
  if (sura < 1 || sura > 114) throw new Error('Нет суры ' + sura);
  if (ayah < 1 || ayah > ayahCount(sura)) throw new Error(`В суре ${sura} нет аята ${ayah}`);
  return offsets[sura - 1] + ayah;
}
export const ayahUrl = (r: Reciter, sura: number, ayah: number) => `${CDN}/audio/${r.kbps}/${r.id}/${globalAyah(sura, ayah)}.mp3`;
export const surahUrl = (r: Reciter, sura: number) => `${CDN}/audio-surah/${r.kbps}/${r.id}/${sura}.mp3`;
/** Нужна ли отдельная басмала перед аятом 1 (в суре 1 она и есть аят 1, в суре 9 её нет). */
export const needsBasmala = (sura: number) => sura !== 1 && sura !== 9;

/** Страница внутри чужой рамки (например, ссылка claude.ai) — там внешние записи браузер не грузит. */
export const embeddedFrame = (() => { try { return window.self !== window.top; } catch { return true; } })();

export interface PlayOptions {
  from?: number;
  to?: number;
  /** Только один аят (from), без продолжения. */
  single?: boolean;
  /** Сколько раз звучит каждый аят. */
  repeat?: number;
  /** Сколько раз проигрывается весь диапазон. */
  rangeRepeat?: number;
  /** Скорость 0.5–2. */
  rate?: number;
  /** После конца суры перейти к следующей. */
  autoNext?: boolean;
}

export type RecStatus = 'idle' | 'loading' | 'playing' | 'paused' | 'error';
export interface RecState {
  status: RecStatus;
  reciter: string | null;
  sura: number | null;
  /** Текущий аят; 0 — басмала; null — запись целой суры. */
  ayah: number | null;
  rep: number;
  /** Номер круга при повторе диапазона (с 0). */
  lap: number;
  from: number;
  to: number;
  error: string | null;
  /** Ссылка на запись, которая не проиграла (чтобы открыть её отдельно). */
  failedUrl: string | null;
}

let st: RecState = { status: 'idle', reciter: null, sura: null, ayah: null, rep: 0, lap: 0, from: 1, to: 1, error: null, failedUrl: null };
const subs = new Set<() => void>();
const set = (p: Partial<RecState>) => { st = { ...st, ...p }; subs.forEach((f) => f()); };
export const useRecitation = () => useSyncExternalStore((cb) => { subs.add(cb); return () => { subs.delete(cb); }; }, () => st, () => st);
export const getRecitation = () => st;

interface Item { url: string; ayah: number | null }
// Один постоянный элемент <audio> на всё время работы: iPhone разрешает ему играть дальше
// (следующие аяты, повторы) после первого нажатия. Новые элементы без нажатия Safari блокирует.
let player: HTMLAudioElement | null = null;
const getPlayer = () => (player ??= new Audio());
let el: HTMLAudioElement | null = null; // текущий (= player), null — ничего не играет
// Элементы только для подгрузки в кэш браузера (сами не играют).
let preloadEl: HTMLAudioElement | null = null;
let warmEl: HTMLAudioElement | null = null;
let queue: Item[] = [];
let pos = 0;
let opts: Required<PlayOptions> = { from: 1, to: 1, single: false, repeat: 1, rangeRepeat: 1, rate: 1, autoNext: false };
let reciter: Reciter = reciterById(null);
let session = 0; // защита от «старых» событий после смены записи

const clamp = (v: number, a: number, b: number) => Math.max(a, Math.min(b, v));

function release() {
  if (el) { el.onended = el.onerror = el.onplaying = null; el.pause(); el = null; }
}

export function stopRecitation() {
  session++;
  release();
  preloadEl = null;
  queue = []; pos = 0;
  set({ status: 'idle', sura: null, ayah: null, rep: 0, lap: 0, error: null });
  media('none');
}
onPlayStopOthers(stopRecitation);

function buildQueue(sura: number): Item[] {
  if (reciter.mode === 'surah') return [{ url: surahUrl(reciter, sura), ayah: null }];
  const q: Item[] = [];
  if (opts.from === 1 && needsBasmala(sura) && !opts.single) q.push({ url: ayahUrl(reciter, 1, 1), ayah: 0 });
  for (let a = opts.from; a <= opts.to; a++) q.push({ url: ayahUrl(reciter, sura, a), ayah: a });
  return q;
}

function preloadNext() {
  const next = queue[pos + 1];
  if (!next) { preloadEl = null; return; }
  const p = preloadEl ?? new Audio();
  p.preload = 'auto';
  if (p.src !== next.url) p.src = next.url;
  preloadEl = p;
}

function playItem(id: number, rep: number) {
  if (id !== session) return;
  const item = queue[pos];
  if (!item) { finishRange(id); return; }
  release();
  // Берём уже подгруженный элемент, если он тот самый.
  const a = getPlayer();
  el = a;
  if (a.src !== item.url) a.src = item.url; else a.currentTime = 0;
  a.playbackRate = opts.rate;
  set({ status: rep > 0 ? st.status : 'loading', ayah: item.ayah, rep, error: null, failedUrl: null });
  a.onplaying = () => { if (id === session) { set({ status: 'playing' }); media('playing'); } };
  a.onended = () => {
    if (id !== session) return;
    if (item.ayah && rep + 1 < opts.repeat) { a.currentTime = 0; set({ rep: rep + 1 }); a.play().catch(() => set({ status: 'paused' })); return; }
    pos++;
    playItem(id, 0);
  };
  a.onerror = () => {
    if (id !== session) return;
    release();
    media('none');
    set({
      status: 'error', failedUrl: item.url,
      error: embeddedFrame
        ? 'На превью-ссылке claude.ai браузер не даёт проигрывать записи с других сайтов. На собственном адресе DALIA плеер работает полностью.'
        : 'Запись не загрузилась. Проверьте интернет; если не помогло — у этого чтеца может не быть записи этой суры.',
    });
  };
  a.play().catch((e: unknown) => {
    if (id !== session) return;
    if (e instanceof DOMException && e.name === 'NotAllowedError') set({ status: 'paused' });
  });
  preloadNext();
  mediaMeta();
}

function finishRange(id: number) {
  if (id !== session) return;
  const sura = st.sura!;
  if (st.lap + 1 < opts.rangeRepeat) {
    set({ lap: st.lap + 1 });
    queue = buildQueue(sura).filter((x) => x.ayah !== 0); // басмала только в первый круг
    pos = 0;
    playItem(id, 0);
    return;
  }
  const wholeSura = opts.from === 1 && opts.to === ayahCount(sura) && !opts.single;
  if (opts.autoNext && wholeSura && sura < 114) {
    const next = sura + 1;
    opts = { ...opts, from: 1, to: ayahCount(next) };
    set({ sura: next, lap: 0, from: 1, to: opts.to });
    queue = buildQueue(next); pos = 0;
    playItem(id, 0);
    return;
  }
  set({ status: 'idle', ayah: null, rep: 0, lap: 0 });
  media('none');
}

/** Заранее подгрузить первую запись, чтобы «Слушать» звучало сразу после нажатия. */
export function warmUp(reciterId: string, sura: number, from = 1) {
  try {
    const r = reciterById(reciterId);
    const url = r.mode === 'surah' ? surahUrl(r, sura) : from === 1 && needsBasmala(sura) ? ayahUrl(r, 1, 1) : ayahUrl(r, sura, from);
    const w = warmEl ?? new Audio();
    w.preload = r.mode === 'surah' ? 'metadata' : 'auto';
    if (w.src !== url) w.src = url;
    warmEl = w;
  } catch { /* нет такого аята — не греем */ }
}

/** Начать чтение суры с заданными параметрами. */
export function playQuran(reciterId: string, sura: number, o: PlayOptions = {}) {
  stopSpeech();
  stopRecitation();
  reciter = reciterById(reciterId);
  const n = ayahCount(sura);
  const from = clamp(o.from ?? 1, 1, n);
  const to = o.single ? from : clamp(o.to ?? n, from, n);
  opts = {
    from: reciter.mode === 'surah' ? 1 : from,
    to: reciter.mode === 'surah' ? n : to,
    single: !!o.single,
    repeat: clamp(o.repeat ?? 1, 1, 20),
    rangeRepeat: clamp(o.rangeRepeat ?? 1, 1, 20),
    rate: clamp(o.rate ?? 1, 0.5, 2),
    autoNext: !!o.autoNext,
  };
  set({ reciter: reciter.id, sura, lap: 0, from: opts.from, to: opts.to });
  queue = buildQueue(sura); pos = 0;
  playItem(session, 0);
}

export function pauseRecitation() {
  if (el && (st.status === 'playing' || st.status === 'loading')) { el.pause(); set({ status: 'paused' }); media('paused'); }
}
export function resumeRecitation() {
  if (el && st.status === 'paused') { stopSpeech(); el.play().then(() => { set({ status: 'playing' }); media('playing'); }).catch(() => set({ status: 'paused' })); }
}
export function toggleRecitation() { st.status === 'paused' ? resumeRecitation() : pauseRecitation(); }
/** Перейти на соседний аят внутри диапазона. */
export function stepAyah(delta: number) {
  if (!el || reciter.mode !== 'ayah' || !queue.length) return;
  const target = clamp(pos + delta, 0, queue.length - 1);
  if (target === pos) return;
  pos = target;
  playItem(session, 0);
}
export function setRecitationRepeat(n: number) { opts.repeat = clamp(n, 1, 20); }
export function setRecitationRate(r: number) { opts.rate = clamp(r, 0.5, 2); if (el) el.playbackRate = opts.rate; }
export function setRecitationAutoNext(v: boolean) { opts.autoNext = v; }

// ---------- Экран блокировки (Media Session) ----------
function media(state: 'playing' | 'paused' | 'none') {
  try { if ('mediaSession' in navigator) navigator.mediaSession.playbackState = state; } catch { /* не поддерживается */ }
}
function mediaMeta() {
  try {
    if (!('mediaSession' in navigator) || st.sura === null) return;
    navigator.mediaSession.metadata = new MediaMetadata({
      title: `${suraTitle(st.sura)} · ${st.ayah ? 'аят ' + st.ayah : st.ayah === 0 ? 'басмала' : 'сура ' + st.sura}`,
      artist: reciter.ru,
      album: 'DALIA — Коран',
      artwork: [{ src: './icons/icon-512.png', sizes: '512x512', type: 'image/png' }],
    });
    navigator.mediaSession.setActionHandler('play', resumeRecitation);
    navigator.mediaSession.setActionHandler('pause', pauseRecitation);
    navigator.mediaSession.setActionHandler('stop', stopRecitation);
    navigator.mediaSession.setActionHandler('previoustrack', reciter.mode === 'ayah' ? () => stepAyah(-1) : null);
    navigator.mediaSession.setActionHandler('nexttrack', reciter.mode === 'ayah' ? () => stepAyah(1) : null);
  } catch { /* не поддерживается */ }
}
