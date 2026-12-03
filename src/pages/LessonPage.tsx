import { Rich } from '../components/Rich';
// Lesson Engine: урок = последовательность шагов.
// Повторение → объяснение → примеры с озвучкой → управляемая практика → упражнения → итог и следующий шаг.
import { useMemo, useState, useRef, useEffect } from 'react';
import {
  lessonById, letterByChar, alphabet, markById, ruleById, readingRules, vowels, makharij, words, nextLessonAfter, unitOfLesson, allLessons,
  type Lesson, type Letter, type Card,
} from '../lib/content';
import { generateForLesson, wordToMeaning, meaningToWord, exerciseForKey, type Exercise } from '../engine/exercises';
import { useAudio } from '../lib/audio';
import { completeLesson, grade, addXp, addTime, getState, setLessonPos } from '../lib/store';
import { letterForms, shuffle, sample } from '../lib/arabic';
import { ExercisePlayer } from '../components/ExercisePlayer';
import { AudioButton, AudioNote } from '../components/Audio';
import { Ar } from '../components/Ar';
import { Icon } from '../components/Icon';
import { Progress } from '../components/Layout';
import { Link, navigate } from '../lib/router';
import { MakharijMap } from '../components/MakharijMap';

type Step =
  | { kind: 'card'; card: Card }
  | { kind: 'letter'; letter: Letter }
  | { kind: 'hamza' }
  | { kind: 'mark'; id: string }
  | { kind: 'long' }
  | { kind: 'rule'; id: string }
  | { kind: 'reading' }
  | { kind: 'zones' }
  | { kind: 'words'; ids: string[] }
  | { kind: 'ex'; ex: Exercise; retry?: boolean };

function warmup(lesson: Lesson): Exercise[] {
  // Краткое повторение: 2 элемента прошлых уроков, которые пора повторить или в которых были ошибки.
  const s = getState();
  const idx = allLessons.findIndex((l) => l.id === lesson.id);
  if (idx <= 1) return [];
  const keys = Object.entries(s.srs).filter(([, it]) => it.due <= Date.now()).sort((a, b) => a[1].due - b[1].due).map(([k]) => k);
  const fromMistakes = s.mistakes.map((m) => m.key);
  const pool = [...new Set([...fromMistakes, ...keys])];
  return pool.map((k) => exerciseForKey(k)).filter(Boolean).slice(0, 2) as Exercise[];
}

function buildSteps(lesson: Lesson, tts: boolean): Step[] {
  const steps: Step[] = [];
  const warm = warmup(lesson);
  if (warm.length) steps.push({ kind: 'card', card: { title: 'Сначала — короткое повторение', text: 'Два вопроса по прошлым урокам, чтобы освежить память.' } }, ...warm.map((ex) => ({ kind: 'ex' as const, ex })));
  (lesson.cards || []).forEach((card) => steps.push({ kind: 'card', card }));
  (lesson.letters || []).forEach((c) => (letterByChar[c] ? steps.push({ kind: 'letter', letter: letterByChar[c] }) : c === 'ء' && steps.push({ kind: 'hamza' })));
  (lesson.vowels || []).forEach((id) => steps.push({ kind: 'mark', id }));
  if (lesson.kind === 'long') steps.push({ kind: 'long' });
  (lesson.rules || []).forEach((id) => steps.push({ kind: 'rule', id }));
  if (lesson.kind === 'makharij') steps.push({ kind: 'zones' });
  if (lesson.reading?.length) steps.push({ kind: 'reading' });

  let exs: Exercise[] = [];
  if (lesson.kind === 'intro') {
    exs = (lesson.quiz || []).map((q, i) => {
      const order = shuffle(q.options.map((_, j) => j));
      return { kind: 'choice', type: 'quiz', prompt: q.q, options: order.map((j) => ({ label: q.options[j] })), answer: order.indexOf(q.answer), explain: q.explain, label: q.q, srsKey: `Q:${lesson.id}:${i}` } as Exercise;
    });
  } else if (lesson.kind === 'words') {
    const pool = words.filter((w) => (lesson.wordCats || []).includes(w.cat) && w.pos === 'n');
    const chosen = sample(pool, 30);
    steps.push({ kind: 'words', ids: chosen.map((w) => w.id) });
    exs = sample(chosen, 12).map((w, i) => (i % 2 ? meaningToWord(w, pool) : wordToMeaning(w, pool)));
  } else {
    exs = generateForLesson(lesson, lesson.kind === 'makharij' ? 8 : 10, tts);
  }
  exs.forEach((ex) => steps.push({ kind: 'ex', ex }));
  return steps;
}

export function LessonPage({ id }: { id: string }) {
  const lesson = lessonById[id];
  const audio = useAudio();
  const [seed, setSeed] = useState(0);
  const steps0 = useMemo(() => (lesson && audio.ready ? buildSteps(lesson, audio.voices.length > 0) : []), [lesson, audio.ready, seed]);
  const [extra, setExtra] = useState<Step[]>([]);
  const [i, setI] = useState(0);
  const [stats, setStats] = useState({ right: 0, total: 0 });
  const [done, setDone] = useState(false);
  const started = useRef(Date.now());
  const answered = useRef<Set<Exercise>>(new Set());

  const [resumed, setResumed] = useState(0);
  useEffect(() => {
    // Продолжаем с того шага, где ученик остановился (если урок тот же и ещё не закончен).
    const pos = seed === 0 ? getState().lessonPos : null;
    const start = pos && pos.id === id && pos.step > 0 && pos.step < steps0.length ? pos.step : 0;
    setI(start); setResumed(start); setExtra([]); setStats({ right: 0, total: 0 }); setDone(false); started.current = Date.now(); answered.current = new Set();
  }, [id, seed, steps0.length]);

  if (!lesson) return <div className="empty">Урок не найден. <Link to="/learn">К программе</Link></div>;
  if (!audio.ready) return <div className="empty">Загрузка…</div>;

  const steps = [...steps0, ...extra];
  const step = steps[i];

  const next = () => {
    if (i + 1 < steps.length) { setI(i + 1); if (i + 1 < steps0.length) setLessonPos(lesson.id, i + 1, steps0.length); window.scrollTo({ top: 0 }); return; }
    finish();
  };
  const finish = () => {
    const score = stats.total ? Math.round((stats.right / stats.total) * 100) : 100;
    completeLesson(lesson.id, score);
    addXp(10 + stats.right * 2);
    addTime(Math.round((Date.now() - started.current) / 1000));
    setDone(true);
  };
  const onAnswer = (ex: Exercise, ok: boolean, retry?: boolean) => {
    if (!retry && !answered.current.has(ex)) {
      answered.current.add(ex);
      setStats((s) => ({ right: s.right + (ok ? 1 : 0), total: s.total + 1 }));
    }
    if (ex.srsKey) grade(ex.srsKey, ok ? (retry ? 3 : 4) : 1, ex.label, lesson.id);
    if (!ok && !retry) setExtra((e) => [...e, { kind: 'ex', ex, retry: true }]);
  };

  if (done) return <Summary lesson={lesson} stats={stats} onRetry={() => setSeed((x) => x + 1)} />;

  return (
    <div className="lesson-shell">
      <div className="lesson-top">
        <button className="btn btn-icon btn-ghost" aria-label="Закрыть урок" onClick={() => navigate('/learn')}><Icon name="x" /></button>
        <Progress value={i / steps.length} />
        <span className="small muted">{i + 1}/{steps.length}</span>
      </div>
      <div className="small muted" style={{ marginBottom: 10 }}>{unitOfLesson[lesson.id]?.title} · <Rich>{lesson.title}</Rich></div>
      {resumed > 0 && i === resumed && (
        <div className="notice row" style={{ marginBottom: 12 }}>
          <span>Продолжаем с шага {resumed + 1}.</span><span className="spacer" />
          <button className="btn small" onClick={() => { setLessonPos(lesson.id, 0, steps0.length); setResumed(0); setI(0); }}>Начать сначала</button>
        </div>
      )}
      {step?.kind === 'ex' ? (
        <>
          {step.retry && <div className="chip chip-gold" style={{ marginBottom: 10 }}>Повтор ошибки</div>}
          <ExercisePlayer key={i} ex={step.ex} onAnswer={(ok) => onAnswer(step.ex, ok, step.retry)} onNext={next} />
        </>
      ) : (
        <div className="step">
          <StepView step={step} lesson={lesson} />
          <button className="btn btn-primary btn-block" style={{ marginTop: 20 }} onClick={next} autoFocus>Дальше</button>
        </div>
      )}
    </div>
  );
}

function StepView({ step, lesson }: { step: Step; lesson: Lesson }) {
  const [zone, setZone] = useState<string | null>('throat');
  if (!step) return null;
  switch (step.kind) {
    case 'card':
      return (
        <div className="card">
          <h2>{step.card.title}</h2>
          <p><Rich>{step.card.text}</Rich></p>
          {step.card.ar && <div style={{ textAlign: 'center' }}><span className="ar ar-lg" lang="ar">{step.card.ar}</span></div>}
        </div>
      );
    case 'letter':
      return <LetterIntro l={step.letter} />;
    case 'hamza':
      return <HamzaIntro />;
    case 'mark': {
      const m = markById[step.id];
      return (
        <div className="card">
          <div className="row"><h2 style={{ margin: 0 }}>{m.nameRu}</h2><span className="ar ar-sm muted" lang="ar">{m.nameAr}</span></div>
          <div style={{ textAlign: 'center', margin: '10px 0' }}>
            <span className="ar ar-xl" lang="ar">{m.example}</span>
            <div className="row" style={{ justifyContent: 'center' }}><AudioButton text={m.example} /></div>
          </div>
          <p><Rich>{m.explain}</Rich></p>
        </div>
      );
    }
    case 'long':
      return (
        <div className="card">
          <h2>Краткий и долгий гласный</h2>
          <table className="t">
            <thead><tr><th>Краткий</th><th>Долгий</th><th>Правило</th></tr></thead>
            <tbody>
              {vowels.long.map((v) => (
                <tr key={v.id}>
                  <td><span className="ar ar-md" lang="ar">{v.short}</span></td>
                  <td><span className="ar ar-md" lang="ar">{v.long}</span> <span className="translit lat">{v.tr}</span> <AudioButton text={v.long} size="sm" /></td>
                  <td className="small"><Rich>{v.rule}</Rich></td>
                </tr>
              ))}
            </tbody>
          </table>
          <div className="row" style={{ marginTop: 14, gap: 6 }} aria-label="Длительность">
            <span className="small muted" style={{ width: 70 }}>краткий</span><div style={{ width: 40, height: 10, borderRadius: 5, background: 'var(--accent)' }} />
          </div>
          <div className="row" style={{ marginTop: 6, gap: 6 }}>
            <span className="small muted" style={{ width: 70 }}>долгий</span><div style={{ width: 80, height: 10, borderRadius: 5, background: 'var(--gold)' }} />
          </div>
          <p className="small muted" style={{ marginTop: 10 }}>{vowels.maddNote}</p>
        </div>
      );
    case 'rule': {
      const r = ruleById[step.id];
      const sun = step.id === 'sun', moon = step.id === 'moon';
      return (
        <div className="card">
          <div className="row"><h2 style={{ margin: 0 }}>{r.title}</h2><span className="ar ar-sm muted" lang="ar">{r.ar}</span></div>
          <p style={{ marginTop: 10 }}><Rich>{r.explain}</Rich></p>
          {(sun || moon) && (
            <div className="letter-grid" style={{ gridTemplateColumns: 'repeat(auto-fill, minmax(52px, 1fr))' }}>
              {(sun ? readingRules.sunLetters : readingRules.moonLetters).map((c) => <div key={c} className="letter-tile"><span className="ar" lang="ar" style={{ fontSize: '1.7rem' }}>{c}</span></div>)}
            </div>
          )}
        </div>
      );
    }
    case 'reading':
      return (
        <div className="card">
          <h2>Читаем</h2>
          <p className="muted small">Прочитай вслух, затем проверь себя прослушиванием. Справа налево!</p>
          <div className="stack">
            {lesson.reading!.map((r) => (
              <div key={r.ar} className="row" style={{ justifyContent: 'space-between', borderBottom: '1px solid var(--border)', paddingBottom: 8 }}>
                <AudioButton text={r.ar} size="sm" />
                <span className="small muted" style={{ flex: 1, textAlign: 'left' }}>{r.ru || ''}</span>
                <Ar ar={r.ar} tr={r.tr} size="md" />
              </div>
            ))}
          </div>
          <AudioNote />
        </div>
      );
    case 'zones': {
      const z = makharij.zones.find((x) => x.id === zone);
      return (
        <div className="card">
          <h2>Пять областей артикуляции</h2>
          <p className="small muted">Нажми на область схемы.</p>
          <MakharijMap active={zone} onPick={setZone} />
          {z && (
            <div className="explain" style={{ marginTop: 12 }}>
              <div className="row"><b>{z.nameRu}</b><span className="ar ar-sm" lang="ar">{z.nameAr}</span></div>
              <p className="small" style={{ margin: '6px 0' }}><Rich>{z.explain}</Rich></p>
              <span className="ar ar-md" lang="ar">{z.letters.join(' ')}</span>
            </div>
          )}
          <p className="small muted" style={{ marginTop: 10 }}>{makharij.note}</p>
        </div>
      );
    }
    case 'words':
      return (
        <div className="card">
          <h2>Новые слова</h2>
          <p className="small muted">Прочитай и послушай. Затем — упражнения на 12 из них; остальные попадут в повторение.</p>
          <div className="stack">
            {step.ids.map((wid) => { const w = words.find((x) => x.id === wid)!; return (
              <div key={w.id} className="row" style={{ justifyContent: 'space-between', borderBottom: '1px solid var(--border)', paddingBottom: 6 }}>
                <AudioButton text={w.ar} size="sm" /><span className="small" style={{ flex: 1 }}>{w.ru}</span><Ar ar={w.ar} tr={w.tr} size="sm" />
              </div>
            ); })}
          </div>
        </div>
      );
    default:
      return null;
  }
}

export function LetterIntro({ l }: { l: Letter }) {
  const f = letterForms(l.char, l.connects);
  return (
    <div className="card">
      <div className="row">
        <h2 style={{ margin: 0 }}>{l.nameRu}</h2>
        <span className="ar ar-sm muted" lang="ar">{l.nameAr}</span>
        <span className="spacer" />
        <span className="chip">{l.translit} · [{l.ipa}]</span>
      </div>
      <div style={{ textAlign: 'center' }}>
        <span className="ar ar-xl" lang="ar">{l.char}</span>
        <div className="row" style={{ justifyContent: 'center' }}>
          <AudioButton text={l.char !== 'ا' ? `${l.nameAr}، ${l.char}َ` : l.nameAr} label="Слушать" />
        </div>
        <p className="small muted">≈ {l.ru}</p>
      </div>
      <div className="forms" style={{ margin: '12px 0' }}>
        {(['isolated', 'initial', 'medial', 'final'] as const).map((k) => (
          <div className="form-cell" key={k}>
            <div className="ar" lang="ar">{f[k]}</div>
            <small>{{ isolated: 'отдельно', initial: 'начало', medial: 'середина', final: 'конец' }[k]}</small>
          </div>
        ))}
      </div>
      {!l.connects && <p className="notice">Эта буква не соединяется со следующей: начальная форма совпадает с отдельной, срединная — с конечной.</p>}
      <p><b>Как произносить.</b> <Rich>{l.articulation}</Rich></p>
      {l.mistakes && l.mistakes !== '—' && <p className="small"><b>Частая ошибка.</b> <Rich>{l.mistakes}</Rich></p>}
      <div className="row" style={{ justifyContent: 'space-around' }}>
        {l.examples.map((e) => (
          <div key={e.ar} className="stack" style={{ alignItems: 'center', gap: 2 }}>
            <Ar ar={e.ar} tr={e.tr} size="sm" />
            <span className="small muted">{e.ru}</span>
          </div>
        ))}
      </div>
      <p className="small muted" style={{ marginTop: 8 }}>Примеры показывают букву в словах — читать их целиком научимся позже.</p>
    </div>
  );
}

export function HamzaIntro() {
  const h = alphabet.hamza;
  return (
    <div className="card">
      <div className="row">
        <h2 style={{ margin: 0 }}>{h.nameRu}</h2>
        <span className="ar ar-sm muted" lang="ar">{h.nameAr}</span>
        <span className="spacer" />
        <span className="chip">{h.translit} · [{h.ipa}]</span>
      </div>
      <div style={{ textAlign: 'center' }}><span className="ar ar-xl" lang="ar">{h.char}</span></div>
      <p><b>Как произносить.</b> <Rich>{h.articulation}</Rich></p>
      <p><b>Где пишется:</b></p>
      <div className="grid grid-3">
        {h.seats.map((x) => (
          <div key={x.ar} className="form-cell"><div className="ar" lang="ar">{x.ar}</div><small>{x.ru}</small></div>
        ))}
      </div>
      <div className="row" style={{ justifyContent: 'space-around', marginTop: 12 }}>
        {h.examples.map((e) => (
          <div key={e.ar} className="stack" style={{ alignItems: 'center', gap: 2 }}>
            <Ar ar={e.ar} tr={e.tr} size="sm" /><span className="small muted">{e.ru}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

function Summary({ lesson, stats, onRetry }: { lesson: Lesson; stats: { right: number; total: number }; onRetry: () => void }) {
  const score = stats.total ? Math.round((stats.right / stats.total) * 100) : 100;
  const nxt = nextLessonAfter(lesson.id);
  const weak = score < 70 && stats.total > 0;
  return (
    <div className="lesson-shell step" style={{ textAlign: 'center', paddingTop: 30 }}>
      <div style={{ fontSize: 56 }}>{score >= 90 ? '🌟' : score >= 70 ? '✨' : '🌱'}</div>
      <h1>Урок пройден</h1>
      <p className="muted"><Rich>{lesson.title}</Rich></p>
      <div className="grid grid-3" style={{ margin: '20px 0' }}>
        <div className="card stat"><b>{score}%</b><span>точность</span></div>
        <div className="card stat"><b>{stats.right}/{stats.total}</b><span>с первой попытки</span></div>
        <div className="card stat"><b>+{10 + stats.right * 2}</b><span>XP</span></div>
      </div>
      {weak ? (
        <p className="notice" style={{ textAlign: 'left' }}>Точность ниже 70%. Советуем пройти урок ещё раз или открыть «Мои ошибки» — так материал закрепится лучше. Следующий урок всё равно доступен.</p>
      ) : (
        <p className="muted">Ошибки попали в повторение — система напомнит о них в нужный момент.</p>
      )}
      <div className="stack" style={{ marginTop: 18 }}>
        {nxt && <button className="btn btn-primary btn-block" onClick={() => navigate('/lesson/' + nxt.id)}>Следующий урок: {nxt.title}</button>}
        {!nxt && <Link to="/practice" className="btn btn-primary btn-block">К практике</Link>}
        <button className="btn btn-block" onClick={onRetry}><Icon name="refresh" size={18} /> Пройти ещё раз</button>
        <Link to="/learn" className="btn btn-ghost btn-block">К программе</Link>
      </div>
    </div>
  );
}
