// Упражнения курсов грамматики, таджвида и Корана.
// Ключи повторения: G:урок:№ · TJ:урок:№ (вопрос) · TJE:урок:№ (правило в примере) · QW:id (слово Корана)
// · QF:id (найти слово в аяте) · QA:сура:аят (чтение аята).
import type { ChoiceEx, Option } from './exercises';
import { grById, grammar, tjById, tajweed, qwords, quran, type GrLesson, type TjLesson, type QWord } from '../lib/content';
import { shuffle, pick } from '../lib/arabic';

const choice = (correct: Option, wrong: Option[], rnd: () => number) => {
  const uniq: Option[] = [];
  for (const o of wrong) if (o.label !== correct.label && !uniq.some((u) => u.label === o.label)) uniq.push(o);
  const all = shuffle([correct, ...uniq.slice(0, 3)], rnd);
  return { options: all, answer: all.indexOf(correct) };
};
const isAr = (s: string) => /[؀-ۿ]/.test(s) && !/[а-яА-Я]/.test(s);

export function grammarQuiz(l: GrLesson, rnd = Math.random): ChoiceEx[] {
  return l.quiz.map((q, i) => grammarQ(l, i, rnd)).filter(Boolean) as ChoiceEx[];
}
function grammarQ(l: GrLesson, i: number, rnd = Math.random): ChoiceEx | null {
  const q = l.quiz[i];
  if (!q) return null;
  const order = shuffle(q.options.map((_, j) => j), rnd);
  return {
    kind: 'choice', type: 'grammar', prompt: q.q, stem: q.ar ? { ar: q.ar } : undefined,
    options: order.map((j) => ({ label: q.options[j], ar: isAr(q.options[j]) })), answer: order.indexOf(q.answer),
    explain: q.explain, srsKey: `G:${l.id}:${i}`, label: `${l.title}: ${q.q}`,
  };
}

/** Метка правила из пояснения: «Изхар: …» → «Изхар». */
export const ruleLabel = (note: string) => {
  const m = note.match(/^([^:—]{3,32}):/);
  return m ? m[1].trim() : null;
};

export function tajweedQuiz(l: TjLesson, rnd = Math.random): ChoiceEx[] {
  const out: ChoiceEx[] = [];
  (l.quiz || []).forEach((_, i) => { const e = tjQ(l, i, rnd); if (e) out.push(e); });
  const ex = (l.examples || []).map((e, i) => ({ e, i, lab: ruleLabel(e.note) })).filter((x) => x.lab);
  const labels = [...new Set(ex.map((x) => x.lab!))];
  if (labels.length >= 2) ex.forEach((x) => { const q = tjE(l, x.i, rnd); if (q) out.push(q); });
  return shuffle(out, rnd).slice(0, 10);
}
function tjQ(l: TjLesson, i: number, rnd = Math.random): ChoiceEx | null {
  const q = l.quiz?.[i];
  if (!q) return null;
  const order = shuffle(q.options.map((_, j) => j), rnd);
  return { kind: 'choice', type: 'tajweed', prompt: q.q, options: order.map((j) => ({ label: q.options[j] })), answer: order.indexOf(q.answer), explain: q.explain, srsKey: `TJ:${l.id}:${i}`, label: q.q };
}
function tjE(l: TjLesson, i: number, rnd = Math.random): ChoiceEx | null {
  const e = l.examples?.[i];
  if (!e) return null;
  const lab = ruleLabel(e.note);
  if (!lab) return null;
  const labels = [...new Set((l.examples || []).map((x) => ruleLabel(x.note)).filter(Boolean) as string[])];
  const o = choice({ label: lab }, shuffle(labels.filter((x) => x !== lab), rnd).map((label) => ({ label })), rnd);
  return { kind: 'choice', type: 'tajweedRule', prompt: `Какое правило действует? (сура ${e.s}, аят ${e.a})`, stem: { ar: e.frag }, ...o,
    explain: e.note, srsKey: `TJE:${l.id}:${i}`, label: `${e.frag} — ${lab}` };
}

export function qwordMeaning(w: QWord, rnd = Math.random): ChoiceEx {
  const o = choice({ label: w.ru }, shuffle(qwords.words.filter((x) => x.id !== w.id), rnd).map((x) => ({ label: x.ru })), rnd);
  return { kind: 'choice', type: 'qword', prompt: `Что значит это слово? (сура ${w.s}, аят ${w.a})`, stem: { ar: w.ar, sub: w.tr }, ...o,
    explain: `${w.ar} — ${w.ru}. Корень: ${w.root}.`, srsKey: 'QW:' + w.id, label: `${w.ar} — ${w.ru}` };
}

/** Найти слово в аяте: варианты — слова того же аята. */
export function qwordFind(w: QWord, rnd = Math.random): ChoiceEx | null {
  const ayah = quran.suras[w.s].ayat[w.a - 1];
  const tokens = [...new Set(ayah.split(' ').filter((t) => t !== w.ar && !t.includes(w.ar) && !w.ar.includes(t) && /[ء-ي]/.test(t)))];
  if (tokens.length < 1) return null;
  const o = choice({ label: w.ar, ar: true }, shuffle(tokens, rnd).map((t) => ({ label: t, ar: true })), rnd);
  return { kind: 'choice', type: 'qfind', prompt: `Найдите в аяте слово «${w.ru}»`, stem: { ar: ayah, sub: `сура ${w.s}, аят ${w.a}` }, ...o,
    explain: `«${w.ru}» — ${w.ar} (${w.tr}).`, srsKey: 'QF:' + w.id, label: `${w.ar} — ${w.ru}` };
}

/** Чтение аята: выбрать правильную транслитерацию среди аятов той же суры. */
export function ayahRead(s: number, a: number, rnd = Math.random): ChoiceEx | null {
  const t = quran.suras[s];
  if (!t) return null;
  const right = t.tr[a - 1];
  const pool = [...t.tr.filter((_, i) => i !== a - 1), ...Object.values(quran.suras).flatMap((x) => x.tr)].filter((x) => x !== right);
  const o = choice({ label: right }, shuffle(pool, rnd).map((label) => ({ label })), rnd);
  return { kind: 'choice', type: 'ayahRead', prompt: `Прочитайте аят и выберите верное чтение (сура ${s}, аят ${a})`, stem: { ar: t.ayat[a - 1] }, ...o,
    explain: `Чтение: ${right}. Смысл (Саблуков): ${t.ru[a - 1]}`, srsKey: `QA:${s}:${a}`, label: `${s}:${a}` };
}

export function courseExerciseForKey(key: string, rnd = Math.random): ChoiceEx | null {
  const [k, a, b] = key.split(':');
  if (k === 'G' && grById[a]) return grammarQ(grById[a], Number(b), rnd);
  if (k === 'TJ' && tjById[a]) return tjQ(tjById[a], Number(b), rnd);
  if (k === 'TJE' && tjById[a]) return tjE(tjById[a], Number(b), rnd);
  if (k === 'QW') { const w = qwords.words.find((x) => x.id === a); return w ? qwordMeaning(w, rnd) : null; }
  if (k === 'QF') { const w = qwords.words.find((x) => x.id === a); return w ? qwordFind(w, rnd) : null; }
  if (k === 'QA') return ayahRead(Number(a), Number(b), rnd);
  return null;
}

export const allGrammar = grammar.lessons;
export const allTajweed = tajweed.lessons;
export { pick };
