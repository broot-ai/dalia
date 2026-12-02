// Интервальное повторение по алгоритму SM-2 (SuperMemo 2, П. Возняк, 1987).
// Оценка q: 0–5. q < 3 — «не вспомнил»: карточка возвращается в начало.

export interface SrsItem {
  ef: number;       // коэффициент лёгкости, ≥ 1.3
  interval: number; // дней до следующего повторения
  reps: number;     // успешных повторений подряд
  due: number;      // время следующего повторения (мс)
  lapses: number;   // сколько раз забыто
  correct: number;
  wrong: number;
  last: number;
}

const DAY = 86_400_000;

export function newItem(now = Date.now()): SrsItem {
  return { ef: 2.5, interval: 0, reps: 0, due: now, lapses: 0, correct: 0, wrong: 0, last: 0 };
}

export function review(item: SrsItem | undefined, q: number, now = Date.now()): SrsItem {
  const it = { ...(item ?? newItem(now)) };
  it.last = now;
  if (q < 3) {
    it.reps = 0;
    it.interval = 0;
    it.lapses += 1;
    it.wrong += 1;
    it.due = now + 10 * 60_000; // вернуть через 10 минут
  } else {
    it.reps += 1;
    it.correct += 1;
    it.interval = it.reps === 1 ? 1 : it.reps === 2 ? 6 : Math.round(it.interval * it.ef);
    it.due = now + it.interval * DAY;
  }
  it.ef = Math.max(1.3, it.ef + (0.1 - (5 - q) * (0.08 + (5 - q) * 0.02)));
  return it;
}

export const isDue = (it: SrsItem, now = Date.now()) => it.due <= now;
/** «Сложное»: низкий коэффициент лёгкости или много ошибок. */
export const isHard = (it: SrsItem) => it.ef < 2.0 || it.lapses >= 3;
/** «Выучено»: два и более успешных повторения подряд. */
export const isLearned = (it: SrsItem) => it.reps >= 2;
/** «Забытое»: было выучено, но последнее повторение — ошибка. */
export const isForgotten = (it: SrsItem) => it.lapses > 0 && it.reps === 0 && it.correct > 0;
