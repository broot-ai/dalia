// Проверка учебного контента перед сборкой. Запуск: node scripts/validate-content.mjs
// Падает с кодом 1, если найдена ошибка — тогда `npm run build` не соберёт проект.
import fs from 'node:fs';

const read = (f) => JSON.parse(fs.readFileSync(new URL('../src/data/' + f, import.meta.url), 'utf8'));
const alphabet = read('alphabet.json');
const vowels = read('vowels.json');
const lessons = read('lessons.json');
const vocab = read('vocabulary.json');
const rules = read('reading-rules.json');
const sources = read('sources.json');

const errors = [];
const warn = [];
const err = (m) => errors.push(m);

// --- Алфавит
if (alphabet.letters.length !== 28) err(`В алфавите ${alphabet.letters.length} букв вместо 28`);
const ids = new Set();
for (const l of alphabet.letters) {
  if (ids.has(l.id)) err(`Повтор id буквы ${l.id}`);
  ids.add(l.id);
  for (const k of ['char', 'nameAr', 'nameRu', 'translit', 'ipa', 'articulation', 'examples']) if (!l[k]) err(`Буква ${l.id}: нет поля ${k}`);
  if ([...l.char].length !== 1) err(`Буква ${l.id}: char должен быть одним символом`);
  if (l.examples.length < 2) err(`Буква ${l.id}: меньше двух примеров`);
}
const nonConnectors = alphabet.letters.filter((l) => !l.connects).map((l) => l.char).sort().join('');
if (nonConnectors !== ['ا', 'د', 'ذ', 'ر', 'ز', 'و'].sort().join('')) err('Неверный список несоединяемых букв: ' + nonConnectors);

// --- Солнечные/лунные
const sm = [...rules.sunLetters, ...rules.moonLetters];
if (rules.sunLetters.length !== 14 || rules.moonLetters.length !== 14 || new Set(sm).size !== 28) err('Солнечных и лунных букв должно быть по 14 без пересечений');

// --- Огласовки
const markById = Object.fromEntries(vowels.marks.map((m) => [m.id, m.mark]));

// --- Уроки: только изученные буквы и знаки
const BASE_MARKS = new Set();
const learnedLetters = new Set();
const learnedMarks = new Set();
const HAMZA_FORMS = { 'أ': ['ا', 'ء'], 'إ': ['ا', 'ء'], 'ؤ': ['و', 'ء'], 'ئ': ['ي', 'ء'] };
const SPECIAL_BY_RULE = { 'ta-marbuta': ['ة'], 'alif-maqsura': ['ى'], 'lam-alif': [], 'hamza-wasl': ['ٱ'] };
let longLearned = false;
const lessonIds = new Set();
let count = 0;
for (const u of lessons.units) {
  for (const ls of u.lessons) {
    count++;
    if (lessonIds.has(ls.id)) err(`Повтор id урока ${ls.id}`);
    lessonIds.add(ls.id);
    (ls.letters || []).forEach((c) => learnedLetters.add(c));
    (ls.vowels || []).forEach((v) => {
      if (!markById[v]) err(`Урок ${ls.id}: неизвестная огласовка ${v}`);
      learnedMarks.add(markById[v]);
    });
    if (ls.kind === 'long') longLearned = true;
    (ls.rules || []).forEach((r) => (SPECIAL_BY_RULE[r] || []).forEach((c) => learnedLetters.add(c)));
    if (ls.kind === 'article') ['ّ', 'ْ'].forEach((m) => learnedMarks.add(m));
    for (const item of ls.reading || []) {
      if (!item.ar || !item.tr) err(`Урок ${ls.id}: пустой элемент чтения`);
      for (const ch of item.ar) {
        if (ch === ' ') continue;
        if (/[ً-ْ]/.test(ch)) {
          if (!learnedMarks.has(ch)) err(`Урок ${ls.id}: «${item.ar}» — знак U+${ch.codePointAt(0).toString(16)} ещё не изучен`);
          continue;
        }
        if (HAMZA_FORMS[ch]) {
          if (!HAMZA_FORMS[ch].every((c) => learnedLetters.has(c))) err(`Урок ${ls.id}: «${item.ar}» — хамза ещё не изучена`);
          continue;
        }
        if (!learnedLetters.has(ch)) err(`Урок ${ls.id}: «${item.ar}» — буква «${ch}» ещё не изучена`);
      }
      // Долгие гласные до урока о долготе: фатха+ا, касра+ي, дамма+و
      if (!longLearned && /َا|ِي(?![ً-ْ])|ُو(?![ً-ْ])/.test(item.ar)) err(`Урок ${ls.id}: «${item.ar}» — долгий гласный до урока о долготе`);
    }
    if (ls.kind === 'intro') for (const q of ls.quiz || []) if (!(q.answer >= 0 && q.answer < q.options.length)) err(`Урок ${ls.id}: неверный индекс ответа`);
  }
}
if (learnedLetters.size < 28) err(`После всех уроков изучено только ${learnedLetters.size} букв`);

// --- Словарь
const seen = new Set();
for (const w of vocab.words) {
  if (seen.has(w.ar)) err(`Повтор слова ${w.ar}`);
  seen.add(w.ar);
  for (const k of ['id', 'ar', 'tr', 'ru', 'pos', 'cat', 'status']) if (!w[k]) err(`Слово ${w.id}: нет поля ${k}`);
  if (!/[ً-ْ]/.test(w.ar)) warn.push(`Слово ${w.ar}: нет огласовок`);
  if (w.status === 'specialist-verified' && !w.reviewer) err(`Слово ${w.ar}: статус «проверено специалистом» без указания проверяющего`);
  if (w.pos === 'v' && !w.verb) err(`Глагол ${w.ar}: нет форм`);
}

// --- Коран: структура, транслитерация, совпадение числа аятов со списком
const quran = read('quran.json');
if (quran.list.length !== 114) err('В списке сур не 114 записей');
if (quran.list.reduce((a, r) => a + r[3], 0) !== 6236) err('Сумма аятов в списке не 6236');
for (const [n, t] of Object.entries(quran.suras)) {
  const meta = quran.list[Number(n) - 1];
  if (t.ayat.length !== meta[3]) err(`Сура ${n}: ${t.ayat.length} аятов, а по списку ${meta[3]}`);
  if (t.ru.length !== t.ayat.length || t.tr.length !== t.ayat.length) err(`Сура ${n}: число строк перевода/транслитерации не совпадает с числом аятов`);
  if (n !== '1' && !t.bismillah) err(`Сура ${n}: нет басмалы`);
}
// --- Полный текст (public/data/quran-text.json)
const full = JSON.parse(fs.readFileSync(new URL('../public/data/quran-text.json', import.meta.url), 'utf8'));
let fullTotal = 0;
for (let n = 1; n <= 114; n++) {
  const s = full.suras[n];
  if (!s) { err(`Полный текст: нет суры ${n}`); continue; }
  fullTotal += s.ar.length;
  if (s.ar.length !== quran.list[n - 1][3] || s.ru.length !== s.ar.length) err(`Полный текст: сура ${n} — неверное число аятов`);
  if ((n === 1 || n === 9) !== !s.b) err(`Полный текст: сура ${n} — басмала`);
  const emb = quran.suras[n];
  if (emb && JSON.stringify(emb.ayat) !== JSON.stringify(s.ar)) err(`Полный текст: сура ${n} не совпадает со встроенной`);
}
if (fullTotal !== 6236) err('Полный текст: всего аятов ' + fullTotal);

// --- Таджвид: каждый пример должен буквально встречаться в указанном аяте
const tajweed = read('tajweed.json');
let tjCount = 0;
for (const l of tajweed.lessons) {
  for (const e of l.examples || []) {
    tjCount++;
    const ayah = quran.suras[e.s]?.ayat[e.a - 1];
    if (!ayah) err(`Таджвид ${l.id}: нет текста для ${e.s}:${e.a}`);
    else if (!ayah.includes(e.frag.normalize('NFC'))) err(`Таджвид ${l.id}: фрагмент «${e.frag}» не найден в ${e.s}:${e.a}`);
    if (!tajweed.colors[e.rule]) err(`Таджвид ${l.id}: неизвестная категория ${e.rule}`);
  }
  for (const q of l.quiz || []) if (!(q.answer >= 0 && q.answer < q.options.length)) err(`Таджвид ${l.id}: неверный индекс ответа`);
}
// --- Слова Корана
for (const w of read('quranic-vocabulary.json').words) {
  const ayah = quran.suras[w.s]?.ayat[w.a - 1];
  if (!ayah || !ayah.includes(w.ar)) err(`Слово Корана ${w.ar} не найдено в ${w.s}:${w.a}`);
}
// --- Грамматика
const grammar = read('grammar.json');
for (const l of grammar.lessons) {
  if (!l.quiz?.length) err(`Грамматика ${l.id}: нет вопросов`);
  for (const q of l.quiz) {
    if (!(q.answer >= 0 && q.answer < q.options.length)) err(`Грамматика ${l.id}: неверный индекс ответа`);
    if (new Set(q.options).size !== q.options.length) err(`Грамматика ${l.id}: повтор вариантов в «${q.q}»`);
  }
  if (l.table) for (const r of l.table.rows) if (r.length !== l.table.head.length) err(`Грамматика ${l.id}: строка таблицы не совпадает с заголовком`);
}

// --- Чтецы
const rc = read('reciters.json');
const rcIds = new Set();
for (const r of rc.reciters) {
  if (!/^ar\.[a-z]+$/.test(r.id)) err(`Чтец: странный id ${r.id}`);
  if (rcIds.has(r.id)) err(`Чтец ${r.id} повторяется`);
  rcIds.add(r.id);
  if (!r.ru || !r.ar || !r.style) err(`Чтец ${r.id}: нет имени или стиля`);
  if (!['ayah', 'surah'].includes(r.mode)) err(`Чтец ${r.id}: mode должен быть ayah или surah`);
  if (![32, 40, 48, 64, 128, 192].includes(r.kbps)) err(`Чтец ${r.id}: недопустимый битрейт ${r.kbps}`);
}
if (!rcIds.has(rc.default)) err('reciters.json: чтец по умолчанию не найден в списке');
if (!rc.termsUrl || !rc.terms) err('reciters.json: нет условий использования');
// --- Видео произношения
const pv = read('pronunciation-videos.json');
const letterIds = new Set(alphabet.letters.map((l) => l.id));
for (const [id, v] of Object.entries(pv.items)) {
  if (!letterIds.has(id)) err(`Видео: нет буквы ${id}`);
  for (const f of ['src', 'author', 'reviewer', 'license', 'addedAt']) if (!v[f]) err(`Видео ${id}: не заполнено поле ${f}`);
  if (v.src && v.src.startsWith('./') && !fs.existsSync(new URL('../public/' + v.src.slice(2), import.meta.url))) err(`Видео ${id}: файл ${v.src} не найден в public/`);
}

// --- Источники
if (!Array.isArray(sources.sources) || sources.sources.length === 0) err('sources.json пуст');

if (warn.length) console.warn('Предупреждения:\n  ' + warn.join('\n  '));
if (errors.length) {
  console.error('Ошибки контента:\n  ' + errors.join('\n  '));
  process.exit(1);
}
console.log(`Контент в порядке: 28 букв, ${count} уроков чтения, ${vocab.words.length} слов; Коран — 114 сур (${fullTotal} аятов), ${Object.keys(quran.suras).length} с транслитерацией; таджвид — ${tajweed.lessons.length} уроков, ${tjCount} примеров; грамматика — ${grammar.lessons.length} уроков; чтецов — ${rc.reciters.length}; видео букв — ${Object.keys(pv.items).length} из 28.`);
