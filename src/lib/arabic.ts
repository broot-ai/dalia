// Утилиты для арабского письма: формы букв, огласовки, транслитерация.

export const HARAKAT_RE = /[ً-ْٰـ]/g;
export const stripHarakat = (s: string) => s.replace(HARAKAT_RE, '');
const ZWJ = '‍';

/** Позиционные формы буквы. Соединение делает шрифт: ZWJ заставляет его выбрать нужную форму. */
export function letterForms(char: string, connects: boolean) {
  return {
    isolated: char,
    initial: connects ? char + ZWJ : char,
    medial: connects ? ZWJ + char + ZWJ : ZWJ + char,
    final: ZWJ + char,
  };
}

/** Делит слово на «графемы»: базовая буква + её огласовки. Пробелы сохраняются. */
export function graphemes(word: string): string[] {
  const out: string[] = [];
  for (const ch of word) {
    if (/[ً-ْٰ]/.test(ch) && out.length) out[out.length - 1] += ch;
    else out.push(ch);
  }
  return out;
}

/** Латинская запись согласного для генерации слогов. */
export const CONS_LAT: Record<string, string> = {
  'ب': 'b', 'ت': 't', 'ث': 'th', 'ج': 'j', 'ح': 'ḥ', 'خ': 'kh', 'د': 'd', 'ذ': 'dh', 'ر': 'r', 'ز': 'z',
  'س': 's', 'ش': 'sh', 'ص': 'ṣ', 'ض': 'ḍ', 'ط': 'ṭ', 'ظ': 'ẓ', 'ع': 'ʿ', 'غ': 'gh', 'ف': 'f', 'ق': 'q',
  'ك': 'k', 'ل': 'l', 'م': 'm', 'ن': 'n', 'ه': 'h', 'و': 'w', 'ي': 'y', 'ء': 'ʾ',
};

export const MARK_SOUND: Record<string, string> = {
  'َ': 'a', 'ِ': 'i', 'ُ': 'u', 'ً': 'an', 'ٍ': 'in', 'ٌ': 'un', 'ْ': '',
};

/**
 * Приблизительная русская подсказка из латинской транслитерации.
 * Только подсказка: русские буквы не передают арабские звуки точно
 * (ح и خ оба дают «х», ص и س — «с» и т. д.).
 */
const RU_MAP: [RegExp, string][] = [
  [/sh/g, 'ш'], [/kh/g, 'х'], [/gh/g, 'г'], [/th/g, 'с'], [/dh/g, 'з'],
  [/ā/g, 'а̄'], [/ī/g, 'ӣ'], [/ū/g, 'ӯ'], [/aw/g, 'ау'], [/ay/g, 'ай'],
  [/ḥ/g, 'х'], [/ṣ/g, 'с'], [/ḍ/g, 'д'], [/ṭ/g, 'т'], [/ẓ/g, 'з'],
  [/ʿ/g, 'ʿ'], [/ʾ/g, 'ʾ'],
  [/b/g, 'б'], [/t/g, 'т'], [/j/g, 'дж'], [/d/g, 'д'], [/r/g, 'р'], [/z/g, 'з'], [/s/g, 'с'],
  [/f/g, 'ф'], [/q/g, 'к'], [/k/g, 'к'], [/l/g, 'л'], [/m/g, 'м'], [/n/g, 'н'], [/h/g, 'х'],
  [/w/g, 'у'], [/y/g, 'й'], [/a/g, 'а'], [/i/g, 'и'], [/u/g, 'у'], [/A/g, 'А'],
];
export function latToRu(tr: string): string {
  let s = tr;
  if (s.startsWith('Allāh')) return 'Аллах';
  // «йа», «йу» → «я», «ю» для удобства чтения
  for (const [re, rep] of RU_MAP) s = s.replace(re, rep);
  return s.replace(/йа(?!̄)/g, 'я').replace(/йу(?!̄)/g, 'ю');
}

export type TranslitMode = 'ru' | 'lat' | 'none';
export function showTranslit(tr: string, mode: TranslitMode) {
  if (mode === 'none') return '';
  return mode === 'ru' ? latToRu(tr) : tr;
}

export function shuffle<T>(arr: T[], rnd = Math.random): T[] {
  const a = arr.slice();
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rnd() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
}
export const pick = <T,>(arr: T[], rnd = Math.random): T => arr[Math.floor(rnd() * arr.length)];
export function sample<T>(arr: T[], n: number, rnd = Math.random): T[] {
  return shuffle(arr, rnd).slice(0, n);
}
