// Типизированный доступ к учебным данным (src/data/*.json) и производные таблицы.
import alphabetJson from '../data/alphabet.json';
import vowelsJson from '../data/vowels.json';
import lessonsJson from '../data/lessons.json';
import vocabJson from '../data/vocabulary.json';
import rulesJson from '../data/reading-rules.json';
import makharijJson from '../data/makharij.json';
import sourcesJson from '../data/sources.json';
import quranJson from '../data/quran.json';
import tajweedJson from '../data/tajweed.json';
import grammarJson from '../data/grammar.json';
import qwordsJson from '../data/quranic-vocabulary.json';


export interface Example { ar: string; tr: string; ru: string }
export interface Letter {
  id: string; char: string; nameAr: string; nameRu: string; translit: string; ipa: string; ru: string;
  connects: boolean; group: string | null; makhraj: string; articulation: string; mistakes: string; examples: Example[];
}
export interface Mark { id: string; mark: string; nameAr: string; nameRu: string; sound: string; ru: string; short: string; explain: string; example: string }
export interface ReadingItem { ar: string; tr: string; ru?: string }
export interface Card { title: string; text: string; ar?: string }
export interface QuizQ { q: string; options: string[]; answer: number; explain: string }
export interface Lesson {
  id: string; title: string; subtitle: string; icon: string; minutes: number;
  kind: 'intro' | 'letters' | 'vowel' | 'long' | 'rule' | 'article' | 'makharij' | 'words';
  letters?: string[]; vowels?: string[]; cards?: Card[]; reading?: ReadingItem[]; quiz?: QuizQ[];
  rules?: string[]; articleType?: 'sun' | 'moon'; wordCats?: string[];
}
export interface Unit { id: string; title: string; titleAr: string; track: string; lessons: Lesson[] }
export interface VerbForms { present: string; presentTr: string; masdar: string; masdarTr: string; imperative: string; imperativeTr: string }
export interface Word {
  id: string; ar: string; plain: string; tr: string; ru: string; en: string; pos: string; cat: string; level: number;
  status: string; plural?: string; root?: string; gender?: string; verb?: VerbForms;
}
export interface Rule { id: string; title: string; ar: string; explain: string }
export interface Zone { id: string; nameAr: string; nameRu: string; letters: string[]; explain: string; sub?: { ru: string; letters: string[] }[] }

export const alphabet = alphabetJson as unknown as {
  letters: Letter[]; note: string;
  hamza: { char: string; nameAr: string; nameRu: string; translit: string; ipa: string; articulation: string; seats: { ar: string; ru: string }[]; examples: Example[] };
  similarGroups: { id: string; letters: string[]; hint: string }[];
};
export const letters = alphabet.letters;
export const letterByChar: Record<string, Letter> = Object.fromEntries(letters.map((l) => [l.char, l]));
export const letterById: Record<string, Letter> = Object.fromEntries(letters.map((l) => [l.id, l]));

export const vowels = vowelsJson as unknown as {
  marks: Mark[]; long: { id: string; short: string; long: string; tr: string; letter: string; rule: string }[];
  diphthongs: { id: string; ar: string; tr: string; rule: string }[]; maddNote: string;
};
export const markById: Record<string, Mark> = Object.fromEntries(vowels.marks.map((m) => [m.id, m]));

export const curriculum = lessonsJson as unknown as {
  methodology: string; units: Unit[]; comingSoon: { id: string; title: string; titleAr: string; text: string }[];
};
export const allLessons: Lesson[] = curriculum.units.flatMap((u) => u.lessons);
export const lessonById: Record<string, Lesson> = Object.fromEntries(allLessons.map((l) => [l.id, l]));
export const unitOfLesson: Record<string, Unit> = Object.fromEntries(curriculum.units.flatMap((u) => u.lessons.map((l) => [l.id, u])));

export const vocab = vocabJson as unknown as {
  words: Word[]; categories: Record<string, string>; pos: Record<string, string>; note: string;
  levels: { id: number; name: string; target: number }[];
};
export const words = vocab.words;
export const wordById: Record<string, Word> = Object.fromEntries(words.map((w) => [w.id, w]));

export const readingRules = rulesJson as unknown as {
  sunLetters: string[]; moonLetters: string[]; rules: Rule[];
  articleExamples: { ar: string; tr: string; ru: string; type: 'sun' | 'moon' }[];
};
export const ruleById: Record<string, Rule> = Object.fromEntries(readingRules.rules.map((r) => [r.id, r]));
export const makharij = makharijJson as unknown as { zones: Zone[]; note: string; status: string };
export const sources = sourcesJson as unknown as {
  sources: { id: string; title: string; use: string; license: string; url?: string }[];
  audio: { current: string; missing: string };
};

/** Буквы и огласовки, изученные к началу (включительно) урока с индексом idx. */
export function knowledgeAt(lessonId: string) {
  const ls = new Set<string>();
  const ms = new Set<string>();
  const reading: ReadingItem[] = [];
  for (const l of allLessons) {
    (l.letters || []).forEach((c) => ls.add(c));
    (l.vowels || []).forEach((v) => ms.add(v));
    if (l.id === lessonId) break;
    reading.push(...(l.reading || []));
  }
  return { letters: [...ls].filter((c) => letterByChar[c]), marks: [...ms], prevReading: reading };
}

export const nextLessonAfter = (id: string): Lesson | undefined => allLessons[allLessons.findIndex((l) => l.id === id) + 1];

// ---------- Коран, таджвид, грамматика ----------

export interface SuraText { bismillah: string | null; ayat: string[]; ru: string[]; tr: string[] }
export type SuraMeta = [number, string, string, number, 'M' | 'D'];
export const quran = quranJson as unknown as {
  source: Record<string, string>; list: SuraMeta[]; suras: Record<string, SuraText>; bismillahTr: string;
};
export const suraMeta = (n: number) => quran.list[n - 1];
import suraNamesRu from '../data/sura-names-ru.json';
/** Название суры по-русски. */
export const suraTitle = (n: number) => suraNamesRu.names[n - 1] || quran.list[n - 1]?.[2] || 'Сура ' + n;
export const hasText = (n: number) => !!quran.suras[String(n)];
export const quranComUrl = (s: number, a?: number) => `https://quran.com/${s}${a ? '/' + a : ''}`;

export interface TjExample { rule: string; s: number; a: number; frag: string; note: string }
export interface TjLesson { id: string; title: string; titleAr: string; icon: string; sections: Card[]; examples?: TjExample[]; quiz?: QuizQ[] }
export const tajweed = tajweedJson as unknown as { riwaya: string; disclaimer: string; colors: Record<string, string>; lessons: TjLesson[] };
export const tjById: Record<string, TjLesson> = Object.fromEntries(tajweed.lessons.map((l) => [l.id, l]));
export const tjExamplesBySura = (s: number) => tajweed.lessons.flatMap((l) => (l.examples || []).filter((e) => e.s === s).map((e) => ({ ...e, lesson: l.id })));

export interface GrQuiz { q: string; ar?: string; options: string[]; answer: number; explain: string }
export interface GrLesson { id: string; track: 'nahw' | 'sarf'; title: string; titleAr: string; icon: string; sections: Card[]; table?: { head: string[]; rows: string[][] }; mistakes?: string[]; quiz: GrQuiz[] }
export const grammar = grammarJson as unknown as { note: string; lessons: GrLesson[] };
export const grById: Record<string, GrLesson> = Object.fromEntries(grammar.lessons.map((l) => [l.id, l]));

export interface QWord { id: string; ar: string; s: number; a: number; tr: string; root: string; ru: string }
export const qwords = qwordsJson as unknown as { note: string; words: QWord[] };

/** Ссылка и название для любого пройденного занятия: урок чтения, грамматика, таджвид, «Мой путь к Корану». */
export function activityLink(id: string): { to: string; title: string } {
  if (lessonById[id]) return { to: '/lesson/' + id, title: lessonById[id].title };
  const g = grammar.lessons.find((l) => l.id === id);
  if (g) return { to: '/grammar/' + id, title: 'Грамматика: ' + g.title };
  const t = tajweed.lessons.find((l) => l.id === id);
  if (t) return { to: '/tajweed/' + id, title: 'Таджвид: ' + t.title };
  if (/^qp-\d$/.test(id)) return { to: '/quran/path/' + id, title: 'Мой путь к Корану, шаг ' + id.slice(3) };
  return { to: '/learn', title: id };
}
