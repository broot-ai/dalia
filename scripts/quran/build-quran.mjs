// Собирает src/data/quran.json из загруженных файлов и проверяет контрольные суммы.
// Источник арабского текста: Tanzil Quran Text (Uthmani), полученный через api.alquran.cloud (издание quran-uthmani).
// Перевод смыслов: Г. С. Саблуков (1878, общественное достояние), издание ru.sablukov.
// Преобразования (только отображение, текст аятов не меняется):
//   • Unicode NFC — канонически эквивалентная форма (порядок огласовок над одной буквой);
//   • удалён служебный символ BOM в начале 1:1;
//   • у сур, кроме 1-й, басмала, которую API приклеивает к 1-му аяту, вынесена в отдельное поле.
import fs from 'node:fs';
import crypto from 'node:crypto';
const dir = new URL('.', import.meta.url);
const rd = (f) => JSON.parse(fs.readFileSync(new URL(f, dir), 'utf8'));
const ar = { ...rd('ar1.json'), ...rd('ar2.json') };
const ru = rd('ru.json');
const sums = rd('sums.json');
const sab = rd('sab.json');
const list = rd('list.json').map((r) => [r[0], r[1].normalize('NFC'), r[2], r[3], r[4]]);
const sha = (x) => crypto.createHash('sha256').update(JSON.stringify(x)).digest('hex');
const nfc = (a) => a.map((s) => s.normalize('NFC'));
const errors = [];
for (const n in ar) {
  if (sha(nfc(ar[n])) !== sums[n][0]) errors.push(`арабский текст суры ${n} не совпадает с источником`);
  if (sha(nfc(ru[n])) !== sab[n]) errors.push(`перевод суры ${n} не совпадает с источником`);
}
if (sha(list) !== '240f6862ba3353e0425bb7760d87258d5d5ec85b6c6f0ebf168993049525551b') errors.push('список сур не совпадает с источником');
if (errors.length) { console.error(errors.join('\n')); process.exit(1); }

const tl = {};
for (const line of fs.readFileSync(new URL('translit.txt', dir), 'utf8').trim().split('\n')) {
  const [n, ...rest] = line.split('|');
  tl[n] = rest;
}
const BASMALA = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'.normalize('NFC');
const suras = {};
for (const n in ar) {
  let ayat = nfc(ar[n]).map((s) => s.replace(/^﻿/, ''));
  let bismillah = null;
  if (n !== '1') {
    const first = ayat[0];
    const plain = first.replace(/^بّ/, 'ب'); // в 97:1 API даёт «بِّسْمِ»
    const m = [BASMALA + ' '].find((b) => plain.normalize('NFC').startsWith(b) || first.startsWith(b));
    const pre = first.startsWith(BASMALA + ' ') ? BASMALA + ' ' : null;
    const idx = first.indexOf('ٱلرَّحِيمِ'.normalize('NFC') + ' ');
    if (idx < 0) throw new Error('нет басмалы в 1-м аяте суры ' + n);
    bismillah = BASMALA;
    ayat[0] = first.slice(idx + ('ٱلرَّحِيمِ'.normalize('NFC') + ' ').length);
  }
  if (tl[n].length !== ayat.length) throw new Error(`транслитерация суры ${n}: ${tl[n].length} строк вместо ${ayat.length}`);
  suras[n] = { bismillah, ayat, ru: nfc(ru[n]), tr: tl[n] };
}
const out = {
  version: 1,
  status: 'auto-verified',
  source: {
    text: 'Tanzil Quran Text (Uthmani, v1.1), tanzil.net — через api.alquran.cloud, издание quran-uthmani',
    license: 'Tanzil: текст распространяется без изменений, с указанием источника и ссылкой на tanzil.net (tanzil.net/docs/Text_License)',
    translation: 'Перевод смыслов: Г. С. Саблуков (1878). Общественное достояние. Язык XIX века: «Бог» вместо «Аллах», «гении» — джинны.',
    transliteration: 'Транслитерация — учебная подсказка DALIA (чтение с остановкой в конце аята). Требует проверки специалистом.',
    verification: 'Текст и перевод сверены по SHA-256 с ответом API при загрузке (2 декабря 2026). Отображение: Unicode NFC; басмала сур 97–114 вынесена в отдельную строку.',
  },
  list,
  suras,
  bismillahTr: tl['0'][0],
};
fs.writeFileSync(new URL('../../src/data/quran.json', dir), JSON.stringify(out));
console.log('quran.json:', Object.keys(suras).length, 'сур,', Object.values(suras).reduce((a, s) => a + s.ayat.length, 0), 'аятов; список', list.length);
