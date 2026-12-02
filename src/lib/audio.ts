// Audio Engine.
//  • Одновременно звучит только одна запись: новая останавливает предыдущую.
//  • Источники по приоритету: проверенная запись из audio-manifest → синтез речи браузера (арабский голос).
//  • Английские и русские голоса для арабского НЕ используются: если арабского голоса нет, честно сообщаем.
//  • Для Корана синтез не применяется никогда: аяты звучат только записями чтецов (src/lib/recitation.ts).
import { useSyncExternalStore } from 'react';
import manifest from '../data/audio-manifest.json';

export type AudioStatus = 'idle' | 'loading' | 'playing' | 'error';
interface AudioState { status: AudioStatus; current: string | null; voices: SpeechSynthesisVoice[]; ready: boolean; error: string | null }

let st: AudioState = { status: 'idle', current: null, voices: [], ready: false, error: null };
const subs = new Set<() => void>();
const set = (p: Partial<AudioState>) => { st = { ...st, ...p }; subs.forEach((f) => f()); };
export const useAudio = () => useSyncExternalStore((cb) => { subs.add(cb); return () => subs.delete(cb); }, () => st, () => st);

const synth: SpeechSynthesis | null = typeof window !== 'undefined' && 'speechSynthesis' in window ? window.speechSynthesis : null;
let el: HTMLAudioElement | null = null;
let rateSetting = 0.8;
let voiceSetting: string | null = null;
export function configureAudio(rate: number, voiceURI: string | null) { rateSetting = rate; voiceSetting = voiceURI; }

function loadVoices() {
  if (!synth) { set({ ready: true }); return; }
  const v = synth.getVoices().filter((x) => /^ar(\b|-|_)/i.test(x.lang));
  set({ voices: v, ready: true });
}
if (synth) {
  loadVoices();
  synth.addEventListener?.('voiceschanged', loadVoices);
  // Safari иногда не присылает событие и отдаёт голоса не сразу — проверяем ещё несколько раз.
  [400, 1200, 3000, 6000].forEach((ms) => setTimeout(loadVoices, ms));
}

export const clearAudioError = () => { if (st.status === 'error') set({ status: 'idle', error: null }); };
export const hasArabicVoice = () => st.voices.length > 0;
export const supportsSpeech = () => !!synth;

const recordings = (manifest as { items: Record<string, string> }).items;
export const hasRecording = (key: string) => !!recordings[key];

// Другие источники звука (чтецы Корана) регистрируются здесь, чтобы одновременно звучало что-то одно.
const others = new Set<() => void>();
export function onPlayStopOthers(fn: () => void) { others.add(fn); return () => { others.delete(fn); }; }

let utter: SpeechSynthesisUtterance | null = null; // держим ссылку: иначе Chrome может «потерять» фразу
let watchdog: ReturnType<typeof setTimeout> | null = null;
let startTimer: ReturnType<typeof setTimeout> | null = null;
let pendingResolve: (() => void) | null = null;
let justCancelled = false;

export function stop() {
  if (watchdog) { clearTimeout(watchdog); watchdog = null; }
  if (startTimer) { clearTimeout(startTimer); startTimer = null; pendingResolve?.(); }
  pendingResolve = null;
  justCancelled = false;
  if (synth && (synth.speaking || synth.pending)) { synth.cancel(); justCancelled = true; }
  utter = null;
  if (el) { el.pause(); el = null; }
  set({ status: 'idle', current: null });
}

/** Проиграть учебный звук. key — ключ записи в audio-manifest (если есть), text — арабский текст для синтеза. */
export function play(text: string, opts: { key?: string; rate?: number; slow?: boolean } = {}): Promise<void> {
  stop();
  others.forEach((f) => f());
  const id = opts.key || text;
  const url = opts.key ? recordings[opts.key] : undefined;
  if (url) {
    return new Promise((resolve) => {
      el = new Audio(url);
      set({ status: 'loading', current: id, error: null });
      el.oncanplay = () => set({ status: 'playing' });
      el.onended = () => { set({ status: 'idle', current: null }); resolve(); };
      el.onerror = () => { set({ status: 'error', current: null, error: 'Запись не загрузилась. Проверь интернет.' }); resolve(); };
      el.play().catch(() => { set({ status: 'error', current: null, error: 'Браузер не дал воспроизвести звук.' }); resolve(); });
    });
  }
  if (synth && !hasArabicVoice()) loadVoices(); // голоса могли появиться только сейчас
  if (!synth || !hasArabicVoice()) {
    set({ status: 'error', current: null, error: 'На этом устройстве нет арабского голоса. iPhone: Настройки → Универсальный доступ → Устный контент → Голоса → Арабский.' });
    return Promise.resolve();
  }
  const sy = synth;
  return new Promise((resolve) => {
    const voice = st.voices.find((v) => v.voiceURI === voiceSetting) || st.voices.find((v) => v.localService) || st.voices[0];
    set({ status: 'loading', current: id, error: null });
    let started = false;
    const speak = (attempt: number) => {
      const u = new SpeechSynthesisUtterance(text);
      utter = u;
      u.voice = voice;
      u.lang = voice.lang;
      u.rate = opts.slow ? 0.55 : opts.rate ?? rateSetting;
      u.onstart = () => { if (utter !== u) return; started = true; if (watchdog) { clearTimeout(watchdog); watchdog = null; } set({ status: 'playing' }); };
      u.onend = () => { if (utter !== u) { resolve(); return; } utter = null; set({ status: 'idle', current: null }); resolve(); };
      u.onerror = (e) => {
        if (utter !== u) { resolve(); return; }
        utter = null;
        if (e.error !== 'interrupted' && e.error !== 'canceled' && e.error !== 'not-allowed') set({ status: 'error', current: null, error: 'Не удалось воспроизвести звук.' });
        else set({ status: 'idle', current: null });
        resolve();
      };
      try { sy.resume(); } catch { /* ignore */ }
      sy.speak(u);
      // Сторож: если голос «не проснулся» — одна повторная попытка, потом честный сброс (без «залипшей» кнопки).
      watchdog = setTimeout(() => {
        watchdog = null;
        if (utter !== u) { resolve(); return; }
        if (started || sy.speaking) return;
        if (attempt === 0) { sy.cancel(); pendingResolve = resolve; startTimer = setTimeout(() => { startTimer = null; pendingResolve = null; speak(1); }, 60); return; }
        utter = null;
        set({ status: 'idle', current: null });
        resolve();
      }, 1800);
    };
    // После cancel() браузеру нужна пауза, иначе первая фраза иногда теряется.
    // iPhone (Safari) разрешает речь только прямо внутри нажатия, поэтому говорим сразу.
    // Короткая пауза нужна лишь если мы только что прервали другую фразу (иначе Chrome её теряет).
    if (!justCancelled) speak(0);
    else {
      pendingResolve = resolve;
      startTimer = setTimeout(() => { startTimer = null; pendingResolve = null; speak(0); }, 40);
    }
  });
}

/** Последовательное воспроизведение списка. */
export async function playSequence(texts: string[], gapMs = 350) {
  for (const t of texts) {
    await play(t);
    if (st.status === 'error') return;
    await new Promise((r) => setTimeout(r, gapMs));
  }
}
