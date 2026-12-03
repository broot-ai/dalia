import { describe, it, expect } from 'vitest';
import { journey, currentLevel, xpRank, achievements, LEVEL_DEFS } from './journey';
import { activityLink, allLessons } from './content';
import { getState, setLessonPos, completeLesson } from './store';
import { plural } from '../pages/Home';

const blank = () => ({ ...getState(), lessons: {}, srs: {}, xp: 0 });

describe('Путь обучения', () => {
  it('6 уровней, у нового ученика всё по нулям, текущий — первый', () => {
    const s = blank();
    const j = journey(s);
    expect(j.length).toBe(6);
    expect(j.every((l) => l.done === 0 && l.total > 0)).toBe(true);
    expect(currentLevel(s).n).toBe(1);
  });
  it('уровни 1 и 2 покрывают все уроки чтения, кроме урока слов', () => {
    const covered = new Set([...LEVEL_DEFS.base, ...LEVEL_DEFS.rules]);
    const missing = allLessons.map((l) => l.id).filter((id) => !covered.has(id));
    expect(missing).toEqual(['l-words1']);
  });
  it('после основ текущим становится уровень 2', () => {
    const s = blank();
    for (const id of LEVEL_DEFS.base) s.lessons[id] = { done: true, best: 90, attempts: 1 };
    expect(currentLevel(s).n).toBe(2);
    expect(achievements(s, 0).find((a) => a.id === 'alphabet')!.got).toBe(true);
  });
});

describe('XP-ступени', () => {
  it('границы ступеней', () => {
    expect(xpRank(0).rank).toBe(1);
    expect(xpRank(99).rank).toBe(1);
    expect(xpRank(100).rank).toBe(2);
    expect(xpRank(250).rank).toBe(3);
    expect(xpRank(175).progress).toBe(0.5);
  });
});

describe('Ссылки на занятия и склонения', () => {
  it('ведут в правильный раздел', () => {
    expect(activityLink('l-bt').to).toBe('/lesson/l-bt');
    expect(activityLink('g-parts').to).toBe('/grammar/g-parts');
    expect(activityLink('t-intro').to).toBe('/tajweed/t-intro');
    expect(activityLink('qp-3').to).toBe('/quran/path/qp-3');
  });
  it('русские окончания', () => {
    expect(plural(1, 'день', 'дня', 'дней')).toBe('день');
    expect(plural(3, 'день', 'дня', 'дней')).toBe('дня');
    expect(plural(11, 'день', 'дня', 'дней')).toBe('дней');
    expect(plural(22, 'день', 'дня', 'дней')).toBe('дня');
  });
});

describe('Позиция в уроке', () => {
  it('запоминается и сбрасывается после завершения урока', () => {
    setLessonPos('l-bt', 5, 18);
    const p = getState().lessonPos!; expect([p.id, p.step, p.total]).toEqual(["l-bt", 5, 18]);
    completeLesson('l-bt', 100);
    expect(getState().lessonPos).toBe(null);
  });
});

describe('Карточки уровней ведут на урок', () => {
  it('Основы и Правила открывают первый непройденный урок', () => {
    const s = blank();
    const j = journey(s);
    expect(j[0].to).toBe('/lesson/intro');
    expect(j[1].to).toBe('/lesson/l-sukun');
    s.lessons['intro'] = { done: true, best: 100, attempts: 1 };
    expect(journey(s)[0].to).toBe('/lesson/l-bt');
    expect(j.every((l) => l.to !== '/learn')).toBe(true);
  });
});
