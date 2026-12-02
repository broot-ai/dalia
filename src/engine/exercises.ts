// Exercise Engine.
// Каждый тип упражнения — генератор: (контекст) → упражнение | null.
// Новый тип добавляется одной записью в GENERATORS — менять экраны не нужно,
// если он использует общий вид 'choice' или 'build'.
import {
  letters, letterByChar, alphabet, allLessons, markById, readingRules, makharij, words, knowledgeAt,
  type Lesson, type ReadingItem, type Letter, type Word,
} from '../lib/content';
import { courseExerciseForKey } from './courses';
import { letterForms, graphemes, CONS_LAT, MARK_SOUND, shuffle, sample, pick, stripHarakat } from '../lib/arabic';

export interface Option { label: string; ar?: boolean; sub?: string }
export interface ChoiceEx {
  kind: 'choice';
  type: string;
  prompt: string;
  stem?: { ar?: string; text?: string; sub?: string; audio?: string; audioOnly?: boolean };
  options: Option[];
  answer: number;
  explain: string;
  srsKey?: string;
  label: string;   // как показать элемент в «Моих ошибках»
  audio?: string;  // что озвучить после ответа
}
export interface BuildEx {
  kind: 'build';
  type: string;
  prompt: string;
  target: string;
  hint?: string;
  tiles: string[];
  explain: string;
  srsKey?: string;
  label: string;
  audio?: string;
}
export type Exercise = ChoiceEx | BuildEx;

export interface Ctx {
  lesson?: Lesson;
  newLetters: Letter[];
  pool: Letter[];             // все изученные буквы
  marks: string[];            // изученные огласовки (id)
  reading: ReadingItem[];     // слова урока
  prevReading: ReadingItem[]; // слова прошлых уроков (для отвлекающих вариантов)
  tts: boolean;               // есть ли арабский голос
  rnd: () => number;
}

const opts = (correct: Option, wrong: Option[], rnd: () => number): { options: Option[]; answer: number } => {
  const uniq: Option[] = [];
  for (const o of wrong) if (o.label !== correct.label && !uniq.some((u) => u.label === o.label)) uniq.push(o);
  const all = shuffle([correct, ...uniq.slice(0, 3)], rnd);
  return { options: all, answer: all.indexOf(correct) };
};
const distractLetters = (l: Letter, pool: Letter[], rnd: () => number) => {
  const grp = l.group ? alphabet.similarGroups.find((g) => g.id === l.group)?.letters || [] : [];
  const similar = grp.filter((c) => c !== l.char).map((c) => letterByChar[c]);
  const rest = shuffle(pool.filter((x) => x.char !== l.char && !similar.includes(x)), rnd);
  const fallback = shuffle(letters.filter((x) => x.char !== l.char), rnd);
  return [...similar, ...rest, ...fallback];
};
const syllable = (l: Letter, markId: string) => l.char + markById[markId].mark;
const syllableTr = (l: Letter, markId: string) => (CONS_LAT[l.char] ?? '') + MARK_SOUND[markById[markId].mark];
const vowelMarks = (ids: string[]) => ids.filter((m) => ['fatha', 'kasra', 'damma'].includes(m));
const consonants = (pool: Letter[]) => pool.filter((l) => l.char !== 'ا');

type Gen = (c: Ctx) => Exercise | null;

export const GENERATORS: Record<string, Gen> = {
  letterByName(c) {
    const l = pick(c.newLetters.length ? c.newLetters : c.pool, c.rnd);
    if (!l) return null;
    const o = opts({ label: l.char, ar: true }, distractLetters(l, c.pool, c.rnd).map((x) => ({ label: x.char, ar: true })), c.rnd);
    return { kind: 'choice', type: 'letterByName', prompt: `Найди букву «${l.nameRu}» (звук ${l.translit})`, ...o,
      explain: `«${l.nameRu}» пишется так: ${l.char}. ${similarHint(l)}`, srsKey: 'L:' + l.char, label: `${l.char} — ${l.nameRu}`, audio: l.nameAr };
  },
  nameByLetter(c) {
    const l = pick(c.newLetters.length ? c.newLetters : c.pool, c.rnd);
    if (!l) return null;
    const o = opts({ label: l.nameRu, sub: l.translit }, distractLetters(l, c.pool, c.rnd).map((x) => ({ label: x.nameRu, sub: x.translit })), c.rnd);
    return { kind: 'choice', type: 'nameByLetter', prompt: 'Как называется эта буква?', stem: { ar: l.char }, ...o,
      explain: `Это ${l.nameRu} (${l.nameAr}), звук [${l.ipa}] — ${l.ru}.`, srsKey: 'L:' + l.char, label: `${l.char} — ${l.nameRu}`, audio: l.nameAr };
  },
  letterBySound(c) {
    if (!c.tts) return null;
    const l = pick(c.newLetters.length ? c.newLetters : c.pool, c.rnd);
    if (!l) return null;
    const o = opts({ label: l.char, ar: true }, distractLetters(l, c.pool, c.rnd).map((x) => ({ label: x.char, ar: true })), c.rnd);
    return { kind: 'choice', type: 'letterBySound', prompt: 'Послушай название и выбери букву', stem: { audio: l.nameAr, audioOnly: true }, ...o,
      explain: `Звучало название буквы ${l.nameRu} — ${l.char}.`, srsKey: 'L:' + l.char, label: `${l.char} — ${l.nameRu}`, audio: l.nameAr };
  },
  similarLetters(c) {
    const cands = c.newLetters.filter((l) => l.group);
    if (!cands.length) return null;
    const l = pick(cands, c.rnd);
    const g = alphabet.similarGroups.find((x) => x.id === l.group)!;
    const options = shuffle(g.letters.map((ch) => ({ label: ch, ar: true })), c.rnd);
    return { kind: 'choice', type: 'similarLetters', prompt: `Похожие буквы: где «${l.nameRu}» (${l.translit})?`, options,
      answer: options.findIndex((o) => o.label === l.char), explain: g.hint, srsKey: 'L:' + l.char, label: `${l.char} — ${l.nameRu}`, audio: l.nameAr };
  },
  letterForm(c) {
    const l = pick(c.newLetters.length ? c.newLetters : c.pool, c.rnd);
    if (!l || l.char === 'ا') return null;
    const f = letterForms(l.char, l.connects);
    const pos = pick(l.connects ? (['initial', 'medial', 'final'] as const) : (['final'] as const), c.rnd);
    const posRu = { initial: 'начальная', medial: 'срединная', final: 'конечная' }[pos];
    const o = opts({ label: l.char, ar: true }, distractLetters(l, c.pool, c.rnd).map((x) => ({ label: x.char, ar: true })), c.rnd);
    return { kind: 'choice', type: 'letterForm', prompt: `Это ${posRu} форма какой буквы?`, stem: { ar: f[pos] }, ...o,
      explain: `Это ${posRu} форма буквы ${l.nameRu} (${l.char}).${l.connects ? '' : ' Эта буква не соединяется со следующей.'}`, srsKey: 'L:' + l.char, label: `${l.char} — ${l.nameRu} (формы)` };
  },
  syllableRead(c) {
    const ms = vowelMarks(c.marks);
    const pool = consonants(c.newLetters.length ? c.newLetters : c.pool);
    if (!ms.length || !pool.length) return null;
    const l = pick(pool, c.rnd);
    const m = pick(ms, c.rnd);
    const right = syllableTr(l, m);
    const wrong: Option[] = [];
    ms.filter((x) => x !== m).forEach((x) => wrong.push({ label: syllableTr(l, x) }));
    distractLetters(l, consonants(c.pool), c.rnd).slice(0, 3).forEach((x) => wrong.push({ label: syllableTr(x, m) }));
    const o = opts({ label: right }, shuffle(wrong, c.rnd), c.rnd);
    return { kind: 'choice', type: 'syllableRead', prompt: 'Как читается слог?', stem: { ar: syllable(l, m) }, ...o,
      explain: `${l.char} — «${l.translit}», ${markById[m].nameRu.toLowerCase()} — «${markById[m].sound}»: ${right}.`, srsKey: `S:${syllable(l, m)}`, label: `${syllable(l, m)} — ${right}`, audio: syllable(l, m) };
  },
  markSound(c) {
    const lessonMarks = c.lesson?.vowels || [];
    const ms = lessonMarks.length ? lessonMarks : c.marks;
    const target = ms.filter((m) => m !== 'sukun' && m !== 'shadda');
    if (!target.length) return null;
    const m = pick(target, c.rnd);
    const l = pick(consonants(c.pool), c.rnd);
    const family = m.startsWith('tanwin') ? ['tanwin-fath', 'tanwin-kasr', 'tanwin-damm'] : ['fatha', 'kasra', 'damma'];
    const options = family.map((x) => ({ label: markById[x].nameRu, sub: '«' + markById[x].sound + '»' }));
    return { kind: 'choice', type: 'markSound', prompt: 'Какая огласовка стоит у буквы?', stem: { ar: syllable(l, m) }, options,
      answer: family.indexOf(m), explain: markById[m].short, srsKey: 'M:' + m, label: `${markById[m].nameRu}`, audio: syllable(l, m) };
  },
  wordRead(c) {
    const items = c.reading.filter((r) => !r.ar.includes(' '));
    if (!items.length) return null;
    const r = pick(items, c.rnd);
    const pool = [...c.reading, ...c.prevReading].filter((x) => x.tr !== r.tr).map((x) => ({ label: x.tr }));
    const o = opts({ label: r.tr }, [...shuffle(pool, c.rnd), ...vowelSwaps(r.tr).map((label) => ({ label }))], c.rnd);
    if (o.options.length < 2) return null;
    return { kind: 'choice', type: 'wordRead', prompt: 'Прочитай слово', stem: { ar: r.ar }, ...o,
      explain: `${r.ar} читается «${r.tr}»${r.ru ? ` — ${r.ru}` : ''}.`, srsKey: 'R:' + r.ar, label: `${r.ar} — ${r.tr}`, audio: r.ar };
  },
  wordMeaning(c) {
    const items = c.reading.filter((r) => r.ru);
    if (items.length < 2) return null;
    const r = pick(items, c.rnd);
    const pool = [...c.reading, ...c.prevReading].filter((x) => x.ru && x.ru !== r.ru).map((x) => ({ label: x.ru! }));
    const o = opts({ label: r.ru! }, shuffle(pool, c.rnd), c.rnd);
    return { kind: 'choice', type: 'wordMeaning', prompt: 'Что значит это слово?', stem: { ar: r.ar, sub: r.tr }, ...o,
      explain: `${r.ar} (${r.tr}) — ${r.ru}.`, srsKey: 'R:' + r.ar, label: `${r.ar} — ${r.ru}`, audio: r.ar };
  },
  buildWord(c) {
    const items = c.reading.filter((r) => !r.ar.includes(' ') && graphemes(r.ar).length >= 2 && graphemes(r.ar).length <= 6);
    if (!items.length) return null;
    const r = pick(items, c.rnd);
    const g = graphemes(r.ar);
    const extra = sample(consonants(c.pool), 2, c.rnd).map((l) => l.char + (pick(vowelMarks(c.marks).map((m) => markById[m].mark), c.rnd) || ''));
    return { kind: 'build', type: 'buildWord', prompt: 'Собери слово из букв (справа налево)', target: r.ar, hint: `${r.tr}${r.ru ? ' — ' + r.ru : ''}`,
      tiles: shuffle([...g, ...extra.filter((e) => !g.includes(e))], c.rnd), explain: `Слово ${r.ar} — «${r.tr}».`, srsKey: 'R:' + r.ar, label: `${r.ar} — ${r.tr}`, audio: r.ar };
  },
  longShort(c) {
    if (c.lesson?.kind !== 'long') return null;
    const l = pick(consonants(c.pool).filter((x) => !['و', 'ي'].includes(x.char)), c.rnd);
    const pairs = [
      { short: l.char + 'َ', long: l.char + 'َا', s: CONS_LAT[l.char] + 'a', lg: CONS_LAT[l.char] + 'ā' },
      { short: l.char + 'ِ', long: l.char + 'ِي', s: CONS_LAT[l.char] + 'i', lg: CONS_LAT[l.char] + 'ī' },
      { short: l.char + 'ُ', long: l.char + 'ُو', s: CONS_LAT[l.char] + 'u', lg: CONS_LAT[l.char] + 'ū' },
    ];
    const p = pick(pairs, c.rnd);
    const wantLong = c.rnd() < 0.5;
    const options = shuffle([{ label: p.short, ar: true }, { label: p.long, ar: true }], c.rnd);
    const ans = options.findIndex((o) => o.label === (wantLong ? p.long : p.short));
    return { kind: 'choice', type: 'longShort', prompt: `Где написано «${wantLong ? p.lg : p.s}»?`, options, answer: ans,
      explain: wantLong ? `Долгий гласный: после огласовки стоит буква-удлинитель — ${p.long}.` : `Краткий гласный: только огласовка, без буквы-удлинителя — ${p.short}.`,
      srsKey: 'S:' + (wantLong ? p.long : p.short), label: `${wantLong ? p.long : p.short} — ${wantLong ? p.lg : p.s}`, audio: wantLong ? p.long : p.short };
  },
  sunMoon(c) {
    if (c.lesson?.kind !== 'article') return null;
    const ex = pick(readingRules.articleExamples, c.rnd);
    const options = [{ label: 'Лунная', sub: 'лям читается' }, { label: 'Солнечная', sub: 'лям не читается' }];
    return { kind: 'choice', type: 'sunMoon', prompt: 'Какая буква после артикля?', stem: { ar: ex.ar }, options, answer: ex.type === 'moon' ? 0 : 1,
      explain: ex.type === 'moon' ? `Лунная буква: лям читается — «${ex.tr}».` : `Солнечная буква: лям не читается, буква удваивается — «${ex.tr}».`,
      srsKey: 'A:' + ex.ar, label: `${ex.ar} — ${ex.tr}`, audio: ex.ar };
  },
  sunMoonLetter(c) {
    if (c.lesson?.kind !== 'article') return null;
    const ch = pick([...readingRules.sunLetters, ...readingRules.moonLetters], c.rnd);
    const isSun = readingRules.sunLetters.includes(ch);
    const options = [{ label: 'Лунная' }, { label: 'Солнечная' }];
    return { kind: 'choice', type: 'sunMoonLetter', prompt: 'Эта буква солнечная или лунная?', stem: { ar: ch }, options, answer: isSun ? 1 : 0,
      explain: `${ch} — ${isSun ? 'солнечная: перед ней лям артикля не читается' : 'лунная: перед ней лям артикля читается'}.`, srsKey: 'SM:' + ch, label: `${ch} — ${isSun ? 'солнечная' : 'лунная'}` };
  },
  makhrajZone(c) {
    if (c.lesson?.kind !== 'makharij') return null;
    // Долгие гласные (الجوف) и гунну (الخيشوم) не спрашиваем: их буквы встречаются и в других областях.
    const zones = makharij.zones.filter((z) => ['throat', 'tongue', 'lips'].includes(z.id));
    const z = pick(zones, c.rnd);
    const ch = pick(z.letters, c.rnd);
    const options = zones.map((x) => ({ label: x.nameRu, sub: x.nameAr }));
    const answer = zones.findIndex((x) => x.id === z.id);
    return { kind: 'choice', type: 'makhrajZone', prompt: `Где образуется звук «${letterByChar[ch]?.nameRu || 'Хамза'}» (${ch})?`, stem: { ar: ch }, options, answer,
      explain: `${ch} — ${z.nameRu} (${z.nameAr}). ${z.explain}`, srsKey: 'MK:' + ch, label: `${ch} — ${z.nameRu}` };
  },
};

function similarHint(l: Letter) {
  if (!l.group) return '';
  return alphabet.similarGroups.find((g) => g.id === l.group)?.hint || '';
}
function vowelSwaps(tr: string): string[] {
  const out = new Set<string>();
  const sw: Record<string, string[]> = { a: ['i', 'u'], i: ['a', 'u'], u: ['a', 'i'] };
  for (let i = 0; i < tr.length; i++) {
    const ch = tr[i];
    if (sw[ch]) sw[ch].forEach((r) => out.add(tr.slice(0, i) + r + tr.slice(i + 1)));
  }
  return [...out].slice(0, 6);
}

/** Какие типы упражнений подходят для урока. */
export function typesFor(lesson: Lesson): string[] {
  switch (lesson.kind) {
    case 'letters': return ['nameByLetter', 'letterByName', 'similarLetters', 'letterForm', 'letterBySound', 'syllableRead', 'wordRead', 'wordMeaning', 'buildWord'];
    case 'vowel': return ['markSound', 'syllableRead', 'wordRead', 'wordMeaning', 'buildWord'];
    case 'long': return ['longShort', 'wordRead', 'wordMeaning', 'buildWord'];
    case 'article': return ['sunMoon', 'sunMoonLetter', 'wordRead', 'wordMeaning'];
    case 'rule': return ['wordRead', 'wordMeaning', 'buildWord'];
    case 'makharij': return ['makhrajZone'];
    default: return [];
  }
}

export function makeCtx(lesson: Lesson, tts: boolean, rnd = Math.random): Ctx {
  const k = knowledgeAt(lesson.id);
  return {
    lesson,
    newLetters: (lesson.letters || []).map((c) => letterByChar[c]).filter(Boolean),
    pool: k.letters.map((c) => letterByChar[c]),
    marks: k.marks,
    reading: lesson.reading || [],
    prevReading: k.prevReading,
    tts,
    rnd,
  };
}

/** Генерирует n упражнений для урока, равномерно чередуя типы и избегая повторов. */
export function generateForLesson(lesson: Lesson, n: number, tts: boolean, rnd = Math.random): Exercise[] {
  const ctx = makeCtx(lesson, tts, rnd);
  const types = typesFor(lesson);
  const out: Exercise[] = [];
  const seen = new Set<string>();
  let guard = 0;
  let i = Math.floor(rnd() * types.length);
  while (out.length < n && guard++ < n * 25) {
    const t = types[i++ % types.length];
    const ex = GENERATORS[t]?.(ctx);
    if (!ex) continue;
    const sig = ex.type + '|' + (ex.kind === 'choice' ? (ex.stem?.ar || ex.stem?.audio || '') + ex.options[ex.answer].label : ex.target);
    if (seen.has(sig)) continue;
    seen.add(sig);
    out.push(ex);
  }
  return out;
}

// ---------- Упражнения для словаря и повторения ----------
export function wordToMeaning(w: Word, pool: Word[], rnd = Math.random): ChoiceEx {
  const o = opts({ label: w.ru }, shuffle(pool.filter((x) => x.id !== w.id && x.ru !== w.ru), rnd).map((x) => ({ label: x.ru })), rnd);
  return { kind: 'choice', type: 'vocabMeaning', prompt: 'Что значит это слово?', stem: { ar: w.ar, sub: w.tr }, ...o,
    explain: `${w.ar} (${w.tr}) — ${w.ru}.`, srsKey: 'W:' + w.id, label: `${w.ar} — ${w.ru}`, audio: w.ar };
}
export function meaningToWord(w: Word, pool: Word[], rnd = Math.random): ChoiceEx {
  const o = opts({ label: w.ar, ar: true }, shuffle(pool.filter((x) => x.id !== w.id && x.cat === w.cat), rnd).concat(shuffle(pool, rnd)).filter((x) => x.id !== w.id).map((x) => ({ label: x.ar, ar: true })), rnd);
  return { kind: 'choice', type: 'vocabWord', prompt: `Как по-арабски «${w.ru}»?`, ...o,
    explain: `«${w.ru}» — ${w.ar} (${w.tr}).`, srsKey: 'W:' + w.id, label: `${w.ar} — ${w.ru}`, audio: w.ar };
}
export function letterReview(l: Letter, rnd = Math.random): ChoiceEx {
  const g = rnd() < 0.5 ? GENERATORS.nameByLetter : GENERATORS.letterByName;
  return g({ newLetters: [l], pool: letters, marks: [], reading: [], prevReading: [], tts: false, rnd }) as ChoiceEx;
}

/** Упражнение для ключа интервального повторения (буква, слово, слог или слово урока). */
export function exerciseForKey(key: string, rnd = Math.random): Exercise | null {
  const [kind, ...restParts] = key.split(':');
  const rest = restParts.join(':');
  if (kind === 'L' && letterByChar[rest]) return letterReview(letterByChar[rest], rnd);
  if (kind === 'W') {
    const w = words.find((x) => x.id === rest);
    if (!w) return null;
    return rnd() < 0.5 ? wordToMeaning(w, words, rnd) : meaningToWord(w, words, rnd);
  }
  if (kind === 'M' && markById[rest]) {
    const fam = rest.startsWith('tanwin') ? ['tanwin-fath', 'tanwin-kasr', 'tanwin-damm'] : ['fatha', 'kasra', 'damma'];
    if (!fam.includes(rest)) return null;
    const l = pick(letters.filter((x) => !['ا', 'و', 'ي'].includes(x.char)), rnd);
    return { kind: 'choice', type: 'markSound', prompt: 'Какая огласовка стоит у буквы?', stem: { ar: l.char + markById[rest].mark },
      options: fam.map((x) => ({ label: markById[x].nameRu, sub: '«' + markById[x].sound + '»' })), answer: fam.indexOf(rest),
      explain: markById[rest].short, srsKey: key, label: markById[rest].nameRu, audio: l.char + markById[rest].mark };
  }
  if (kind === 'SM') {
    const isSun = readingRules.sunLetters.includes(rest);
    return { kind: 'choice', type: 'sunMoonLetter', prompt: 'Эта буква солнечная или лунная?', stem: { ar: rest }, options: [{ label: 'Лунная' }, { label: 'Солнечная' }],
      answer: isSun ? 1 : 0, explain: `${rest} — ${isSun ? 'солнечная' : 'лунная'}.`, srsKey: key, label: `${rest} — ${isSun ? 'солнечная' : 'лунная'}` };
  }
  if (kind === 'MK') {
    const zones = makharij.zones.filter((z) => ['throat', 'tongue', 'lips'].includes(z.id));
    const answer = zones.findIndex((z) => z.letters.includes(rest));
    if (answer < 0) return null;
    return { kind: 'choice', type: 'makhrajZone', prompt: `Где образуется звук ${rest}?`, stem: { ar: rest }, options: zones.map((z) => ({ label: z.nameRu, sub: z.nameAr })),
      answer, explain: `${rest} — ${zones[answer].nameRu}.`, srsKey: key, label: `${rest} — ${zones[answer].nameRu}` };
  }
  if (kind === 'Q') {
    const [lid, qi] = rest.split(':');
    const q = allLessons.find((l) => l.id === lid)?.quiz?.[Number(qi)];
    if (!q) return null;
    const order = shuffle(q.options.map((_, j) => j), rnd);
    return { kind: 'choice', type: 'quiz', prompt: q.q, options: order.map((j) => ({ label: q.options[j] })), answer: order.indexOf(q.answer), explain: q.explain, srsKey: key, label: q.q };
  }
  if (kind === 'A') {
    const ex = readingRules.articleExamples.find((e) => e.ar === rest);
    if (ex) return { kind: 'choice', type: 'sunMoon', prompt: 'Какая буква после артикля?', stem: { ar: ex.ar }, options: [{ label: 'Лунная', sub: 'лям читается' }, { label: 'Солнечная', sub: 'лям не читается' }],
      answer: ex.type === 'moon' ? 0 : 1, explain: `«${ex.tr}» — ${ex.type === 'moon' ? 'лунная буква' : 'солнечная буква'}.`, srsKey: key, label: `${ex.ar} — ${ex.tr}`, audio: ex.ar };
  }
  if (kind === 'R' || kind === 'S') {
    // слово или слог из урока: найдём урок, где оно встречается
    const all = allLessons.flatMap((l) => (l.reading || []).map((r) => ({ r, l })));
    const hit = all.find((x) => x.r.ar === rest);
    if (hit) {
      const ctx = makeCtx(hit.l, false, rnd);
      ctx.reading = [hit.r, ...(hit.l.reading || []).filter((r) => r.ar !== rest)];
      const others = ctx.reading.slice(1);
      const tr = hit.r.tr;
      const pool = [...others, ...ctx.prevReading].map((x) => ({ label: x.tr }));
      const o = opts({ label: tr }, [...shuffle(pool, rnd), ...vowelSwaps(tr).map((label) => ({ label }))], rnd);
      return { kind: 'choice', type: 'wordRead', prompt: 'Прочитай', stem: { ar: rest }, ...o, explain: `${rest} — «${tr}»${hit.r.ru ? ', ' + hit.r.ru : ''}.`, srsKey: key, label: `${rest} — ${tr}`, audio: rest };
    }
    if (kind === 'S') {
      // слог, сгенерированный на лету: буква + огласовка
      const base = letterByChar[stripHarakat(rest)[0]];
      if (!base) return null;
      const mark = [...rest].find((ch) => MARK_SOUND[ch] !== undefined);
      if (!mark) return null;
      const LONG: Record<string, string> = { 'ا': 'ā', 'ي': 'ī', 'و': 'ū' };
      const last = rest[rest.length - 1];
      const right = (CONS_LAT[base.char] || '') + (LONG[last] && rest.length > 2 ? LONG[last] : MARK_SOUND[mark]);
      const wrong = ['a', 'i', 'u'].map((v) => (CONS_LAT[base.char] || '') + v).filter((x) => x !== right).map((label) => ({ label }));
      const o = opts({ label: right }, wrong, rnd);
      return { kind: 'choice', type: 'syllableRead', prompt: 'Как читается слог?', stem: { ar: rest }, ...o, explain: `${rest} — «${right}».`, srsKey: key, label: `${rest} — ${right}`, audio: rest };
    }
  }
  return courseExerciseForKey(key, rnd);
}
