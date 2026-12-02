import { describe, it, expect } from 'vitest';
import { globalAyah, ayahUrl, surahUrl, reciterById, reciters, needsBasmala, ayahCount } from './recitation';

describe('Плеер чтецов', () => {
  it('сквозной номер аята совпадает с alquran.cloud', () => {
    expect(globalAyah(1, 1)).toBe(1);
    expect(globalAyah(2, 1)).toBe(8);
    expect(globalAyah(112, 1)).toBe(6222); // сверено с api.alquran.cloud/v1/surah/112/ar.alafasy
    expect(globalAyah(114, 6)).toBe(6236);
  });
  it('несуществующий аят — ошибка, а не чужая запись', () => {
    let threw = false;
    try { globalAyah(112, 5); } catch { threw = true; }
    expect(threw).toBe(true);
  });
  it('адреса записей совпадают с ответом API', () => {
    expect(ayahUrl(reciterById('ar.alafasy'), 112, 1)).toBe('https://cdn.islamic.network/quran/audio/128/ar.alafasy/6222.mp3');
    expect(ayahUrl(reciterById('ar.abdurrahmaansudais'), 112, 1)).toBe('https://cdn.islamic.network/quran/audio/192/ar.abdurrahmaansudais/6222.mp3');
    expect(surahUrl(reciterById('ar.muhammadalluhaidan'), 112)).toBe('https://cdn.islamic.network/quran/audio-surah/128/ar.muhammadalluhaidan/112.mp3');
    expect(surahUrl(reciterById('ar.yasseraldossari'), 112)).toBe('https://cdn.islamic.network/quran/audio-surah/128/ar.yasseraldossari/112.mp3');
  });
  it('неизвестный чтец → чтец по умолчанию', () => {
    expect(reciterById('nope').id).toBe('ar.alafasy');
    expect(reciters.length).toBe(17);
  });
  it('басмала: не в 1-й и не в 9-й суре', () => {
    expect(needsBasmala(1)).toBe(false);
    expect(needsBasmala(9)).toBe(false);
    expect(needsBasmala(2)).toBe(true);
  });
  it('в списке есть запрошенные чтецы', () => {
    for (const id of ['ar.alafasy', 'ar.muhammadalluhaidan', 'ar.abdurrahmaansudais', 'ar.minshawi', 'ar.yasseraldossari'])
      expect(reciters.map((r) => r.id)).toContain(id);
    expect(ayahCount(2)).toBe(286);
  });
});
