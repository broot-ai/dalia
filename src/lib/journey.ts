// Путь обучения Dália: 6 уровней, XP-ступени и достижения.
// Всё считается из уже сохранённого прогресса — новых данных не хранится, поэтому
// ничего не может «разойтись» с реальным состоянием ученика.
import type { State } from './store';
import { allLessons, curriculum, words, letters, grammar, tajweed } from './content';

const DONE_REPS = 2; // слово/слог считаем освоенным после 2 успешных повторений подряд

export interface JourneyLevel {
  n: number;
  id: string;
  title: string;
  subtitle: string;
  /** Куда вести ученика. */
  to: string;
  done: number;
  total: number;
  /** Что именно считаем (для подписи). */
  unit: string;
}

const lessonsOfUnits = (ids: string[]) => curriculum.units.filter((u) => ids.includes(u.id)).flatMap((u) => u.lessons.map((l) => l.id));
/** Первый непройденный урок уровня — туда и ведёт карточка уровня. */
const firstOpen = (s: State, ids: string[], fallback: string) => {
  const id = ids.find((x) => !s.lessons[x]?.done);
  return id ? '/lesson/' + id : fallback;
};
const count = (s: State, ids: string[]) => ids.filter((id) => s.lessons[id]?.done).length;
const learnedKeys = (s: State, prefix: string) => Object.entries(s.srs).filter(([k, v]) => k.startsWith(prefix) && v.reps >= DONE_REPS).length;

export const LEVEL_DEFS = {
  base: [...lessonsOfUnits(['u0', 'u1', 'u2', 'u3', 'u4']), 'l-makharij'],
  rules: lessonsOfUnits(['u5', 'u6']),
  quran: ['qp-1', 'qp-2', 'qp-3', 'qp-4', 'qp-5', 'qp-6', 'qp-7'],
};
const READING_TARGET = 40; // слогов и слов для чтения, освоенных в повторении

export function journey(s: State): JourneyLevel[] {
  const gr = grammar.lessons.map((l) => l.id);
  const tj = tajweed.lessons.map((l) => l.id);
  const readLearned = learnedKeys(s, 'R:') + learnedKeys(s, 'S:');
  return [
    { n: 1, id: 'base', title: 'Основы', subtitle: 'Алфавит, звуки, формы и соединение букв', to: firstOpen(s, LEVEL_DEFS.base, '/alphabet'), done: count(s, LEVEL_DEFS.base), total: LEVEL_DEFS.base.length, unit: 'уроков' },
    { n: 2, id: 'rules', title: 'Правила чтения', subtitle: 'Сукун, долгота, шадда, танвин, артикль, хамза', to: firstOpen(s, LEVEL_DEFS.rules, '/rules'), done: count(s, LEVEL_DEFS.rules), total: LEVEL_DEFS.rules.length, unit: 'уроков' },
    { n: 3, id: 'reading', title: 'Практика чтения', subtitle: 'Слоги и слова до автоматизма', to: s.lessons['l-words1']?.done ? '/practice' : '/lesson/l-words1',
      done: Math.min(READING_TARGET, readLearned + (s.lessons['l-words1']?.done ? 5 : 0)), total: READING_TARGET, unit: 'слогов и слов' },
    { n: 4, id: 'vocab', title: 'Словарный запас', subtitle: 'Выражения, семья, числа, еда, глаголы…', to: '/dictionary', done: learnedKeys(s, 'W:'), total: words.length, unit: 'слов' },
    { n: 5, id: 'grammar', title: 'Грамматика', subtitle: 'Род, число, определённость, предложение, глагол', to: '/grammar', done: count(s, gr), total: gr.length, unit: 'уроков' },
    { n: 6, id: 'quran', title: 'Переход к Корану', subtitle: 'Таджвид и «Мой путь к Корану»', to: '/quran', done: count(s, tj) + count(s, LEVEL_DEFS.quran), total: tj.length + LEVEL_DEFS.quran.length, unit: 'шагов' },
  ];
}

/** Текущий уровень — первый, пройденный меньше чем на 80 %. */
export function currentLevel(s: State): JourneyLevel {
  const j = journey(s);
  return j.find((l) => l.done / l.total < 0.8) || j[j.length - 1];
}

// ---------- XP-ступени ----------
const XP_STEPS = [0, 100, 250, 500, 900, 1400, 2000, 2800, 3800, 5000, 6500, 8500, 11000, 14000, 18000];
export function xpRank(xp: number) {
  let i = 0;
  while (i + 1 < XP_STEPS.length && xp >= XP_STEPS[i + 1]) i++;
  const from = XP_STEPS[i];
  const to = XP_STEPS[i + 1] ?? from + 5000;
  return { rank: i + 1, from, to, progress: Math.min(1, (xp - from) / (to - from)) };
}

// ---------- Достижения ----------
export interface Achievement { id: string; title: string; desc: string; got: boolean; icon: string }

export function achievements(s: State, streakDays: number): Achievement[] {
  const lessonsDone = allLessons.filter((l) => s.lessons[l.id]?.done).length;
  const learnedLetterSet = new Set(allLessons.filter((l) => s.lessons[l.id]?.done).flatMap((l) => l.letters || []));
  const lettersLearned = letters.filter((l) => learnedLetterSet.has(l.char)).length;
  const wordsLearned = learnedKeys(s, 'W:');
  const grDone = count(s, grammar.lessons.map((l) => l.id));
  const tjDone = count(s, tajweed.lessons.map((l) => l.id));
  const best = Math.max(0, ...Object.values(s.lessons).map((l) => l.best));
  const a = (id: string, title: string, desc: string, got: boolean, icon: string): Achievement => ({ id, title, desc, got, icon });
  return [
    a('first', 'Первый шаг', 'Пройти первый урок', lessonsDone >= 1, 'check'),
    a('letters7', 'Семь букв', 'Выучить 7 букв', lettersLearned >= 7, 'alphabet'),
    a('alphabet', 'Весь алфавит', 'Выучить все 28 букв', lettersLearned >= 28, 'alphabet'),
    a('rules', 'Читаю по правилам', 'Пройти уровень «Правила чтения»', count(s, LEVEL_DEFS.rules) === LEVEL_DEFS.rules.length, 'rules'),
    a('perfect', 'Без ошибок', 'Пройти урок на 100\u00a0%', best >= 100, 'star'),
    a('words50', '50 слов', 'Освоить 50 слов в повторении', wordsLearned >= 50, 'dictionary'),
    a('words150', '150 слов', 'Освоить 150 слов в повторении', wordsLearned >= 150, 'dictionary'),
    a('streak3', 'Три дня подряд', 'Заниматься 3 дня подряд', streakDays >= 3, 'flame'),
    a('streak7', 'Неделя', 'Заниматься 7 дней подряд', streakDays >= 7, 'flame'),
    a('streak30', 'Месяц', 'Заниматься 30 дней подряд', streakDays >= 30, 'flame'),
    a('grammar5', 'Грамматист', 'Пройти 5 уроков грамматики', grDone >= 5, 'grammar'),
    a('tajweed1', 'Первый шаг к таджвиду', 'Пройти урок таджвида', tjDone >= 1, 'tajweed'),
  ];
}
