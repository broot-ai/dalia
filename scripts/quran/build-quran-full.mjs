// Собирает public/data/quran-text.json — текст всех 114 сур (Tanzil Uthmani) и перевод Саблукова.
// Вход: scripts/quran/full.json — файл, сохранённый из api.alquran.cloud (см. SOURCES.md), с контрольными суммами.
// Проверки: SHA-256 файла, SHA-256 каждой суры, число аятов = список сур, совпадение 14 сур с ранее сверенными.
// Преобразования только для отображения: Unicode NFC, без BOM, басмала вынесена в отдельное поле.
import fs from 'node:fs';
import crypto from 'node:crypto';
const dir = new URL('.', import.meta.url);
const raw = fs.readFileSync(new URL('full.json', dir), 'utf8');
const sha = (s) => crypto.createHash('sha256').update(s).digest('hex');
const FILE_SHA = '464a4347c33e52acf945656e191630ffcf3f133702b932c311b07770dc196ac0';
const fail = (m) => { console.error(m); process.exit(1); };
if (sha(raw) !== FILE_SHA) fail('full.json: контрольная сумма файла не совпадает');
const d = JSON.parse(raw);
const list = JSON.parse(fs.readFileSync(new URL('list.json', dir), 'utf8'));
const early = JSON.parse(fs.readFileSync(new URL('sums.json', dir), 'utf8'));
let total = 0;
const RAHIM = 'ٱلرَّحِيمِ'.normalize('NFC') + ' ';
const BASMALA = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ'.normalize('NFC');
const strip = (s) => s.replace(/[ً-ْٰۖ-ۭ]/g, '');
const out = {};
for (let n = 1; n <= 114; n++) {
  const s = d.suras[n];
  if (!s) fail('нет суры ' + n);
  if (sha(JSON.stringify(s.ar)) !== d.hashes[n][0] || sha(JSON.stringify(s.ru)) !== d.hashes[n][1]) fail('сура ' + n + ': контрольная сумма');
  if (early[n] && early[n][0] !== d.hashes[n][0]) fail('сура ' + n + ' не совпадает с ранее сверенной');
  if (s.ar.length !== list[n - 1][3] || s.ru.length !== s.ar.length) fail('сура ' + n + ': число аятов');
  total += s.ar.length;
  const ar = s.ar.map((x) => x.replace(/^﻿/, ''));
  let b = null;
  if (n !== 1 && n !== 9) {
    const i = ar[0].indexOf(RAHIM);
    if (i < 0 || strip(ar[0].slice(0, i + RAHIM.length - 1)) !== strip(BASMALA)) fail('сура ' + n + ': не найдена басмала в 1-м аяте');
    b = BASMALA;
    ar[0] = ar[0].slice(i + RAHIM.length);
  }
  if (n === 9 && strip(ar[0]).startsWith(strip('بسم'))) fail('сура 9 не должна начинаться с басмалы');
  out[n] = { b, ar, ru: s.ru };
}
if (total !== 6236) fail('всего аятов ' + total);
fs.mkdirSync(new URL('../../public/data/', dir), { recursive: true });
const json = JSON.stringify({ v: 1, source: d.source, fileSha256: FILE_SHA, suras: out });
fs.writeFileSync(new URL('../../public/data/quran-text.json', dir), json);
console.log('quran-text.json: 114 сур,', total, 'аятов,', Math.round(json.length / 1024), 'КБ (символов)');
