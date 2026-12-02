import { describe, it, expect } from 'vitest';
import { allLessons, words, letters } from '../lib/content';
import { generateForLesson, exerciseForKey, wordToMeaning, meaningToWord } from './exercises';
import { review, newItem } from '../lib/srs';
import { latToRu, graphemes, stripHarakat } from '../lib/arabic';

describe('Exercise Engine', () => {
  for (const lesson of allLessons.filter((l) => l.kind !== 'intro' && l.kind !== 'words')) {
    it(`урок ${lesson.id}: упражнения корректны`, () => {
      for (const tts of [false, true]) {
        for (let run = 0; run < 20; run++) {
          const exs = generateForLesson(lesson, 10, tts);
          expect(exs.length).toBeGreaterThan(0);
          for (const ex of exs) {
            if (ex.kind === 'choice') {
              expect(ex.options.length).toBeGreaterThanOrEqual(2);
              expect(ex.answer).toBeGreaterThanOrEqual(0);
              expect(ex.answer).toBeLessThan(ex.options.length);
              const labels = ex.options.map((o) => o.label);
              expect(new Set(labels).size).toBe(labels.length);
              if (!tts) expect(ex.stem?.audioOnly).not.toBe(true);
            } else {
              const g = graphemes(ex.target);
              for (const t of g) expect(ex.tiles).toContain(t);
            }
          }
        }
      }
    });
  }
  it('словарные упражнения', () => {
    for (const w of words) {
      const a = wordToMeaning(w, words);
      expect(a.options[a.answer].label).toBe(w.ru);
      const b = meaningToWord(w, words);
      expect(b.options[b.answer].label).toBe(w.ar);
      expect(new Set(b.options.map((o) => o.label)).size).toBe(b.options.length);
    }
  });
  it('каждый srsKey из уроков можно повторить', () => {
    for (const lesson of allLessons.filter((l) => l.kind !== 'intro' && l.kind !== 'words')) {
      for (let run = 0; run < 15; run++) {
        for (const ex of generateForLesson(lesson, 10, true)) {
          if (ex.srsKey) expect(exerciseForKey(ex.srsKey)).not.toBeNull();
        }
      }
    }
    expect(exerciseForKey('Q:intro:0')).not.toBeNull();
  });
  it('повторение по ключам', () => {
    for (const l of letters) expect(exerciseForKey('L:' + l.char)).not.toBeNull();
    expect(exerciseForKey('W:' + words[0].id)).not.toBeNull();
    expect(exerciseForKey('R:كَتَبَ')).not.toBeNull();
    const s = exerciseForKey('S:بَا');
    expect(s && s.kind === 'choice' && s.options[s.answer].label).toBe('bā');
  });
});

describe('SM-2', () => {
  it('интервалы растут при правильных ответах', () => {
    let it0 = newItem(0);
    it0 = review(it0, 4, 0); expect(it0.interval).toBe(1);
    it0 = review(it0, 4, 0); expect(it0.interval).toBe(6);
    it0 = review(it0, 4, 0); expect(it0.interval).toBeGreaterThan(6);
  });
  it('ошибка сбрасывает серию', () => {
    let it0 = review(review(newItem(0), 5, 0), 5, 0);
    it0 = review(it0, 1, 0);
    expect(it0.reps).toBe(0); expect(it0.lapses).toBe(1); expect(it0.ef).toBeGreaterThanOrEqual(1.3);
  });
});

describe('Арабские утилиты', () => {
  it('графемы и огласовки', () => {
    expect(graphemes('كَتَبَ')).toEqual(['كَ', 'تَ', 'بَ']);
    expect(stripHarakat('كِتَاب')).toBe('كتاب');
  });
  it('русская подсказка', () => {
    expect(latToRu('kataba')).toBe('катаба');
    expect(latToRu('shams')).toBe('шамс');
  });
});

import { grammar, tajweed, qwords, quran } from '../lib/content';
import { grammarQuiz, tajweedQuiz, qwordMeaning, qwordFind, ayahRead } from './courses';

describe('Курсы: грамматика, таджвид, Коран', () => {
  const check = (ex: any) => {
    expect(ex.options.length).toBeGreaterThanOrEqual(2);
    expect(ex.answer).toBeGreaterThanOrEqual(0);
    expect(ex.answer).toBeLessThan(ex.options.length);
    expect(new Set(ex.options.map((o: any) => o.label)).size).toBe(ex.options.length);
    expect(exerciseForKey(ex.srsKey)).not.toBeNull();
  };
  it('грамматика', () => { for (const l of grammar.lessons) for (let r = 0; r < 5; r++) grammarQuiz(l).forEach(check); });
  it('таджвид', () => { for (const l of tajweed.lessons) for (let r = 0; r < 5; r++) { const q = tajweedQuiz(l); expect(q.length).toBeGreaterThan(0); q.forEach(check); } });
  it('слова Корана и чтение аятов', () => {
    for (const w of qwords.words) { check(qwordMeaning(w)); const f = qwordFind(w); if (f) check(f); }
    for (const [s, t] of Object.entries(quran.suras)) t.ayat.forEach((_, i) => check(ayahRead(Number(s), i + 1)!));
  });
});
