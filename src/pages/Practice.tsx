// Spaced Repetition: разделы повторения, сессия упражнений, карточки и «Послушай и повтори».
import { useMemo, useState, useRef, useEffect } from 'react';
import { useStore, grade, addXp, getState } from '../lib/store';
import { isDue, isHard, isLearned, isForgotten } from '../lib/srs';
import { words, wordById, letters } from '../lib/content';
import { exerciseForKey, wordToMeaning, meaningToWord, letterReview, type Exercise } from '../engine/exercises';
import { sample, shuffle } from '../lib/arabic';
import { Link, navigate } from '../lib/router';
import { PageHead, Progress } from '../components/Layout';
import { ExercisePlayer } from '../components/ExercisePlayer';
import { AudioButton, AudioNote } from '../components/Audio';
import { Ar } from '../components/Ar';
import { Icon } from '../components/Icon';
import { play } from '../lib/audio';
import { learnedLetters } from './Home';

type Mode = 'due' | 'mistakes' | 'hard' | 'forgotten' | 'favorites' | 'learned' | 'new' | 'letters';
const TITLES: Record<Mode, string> = {
  due: 'Повторить сегодня', mistakes: 'Мои ошибки', hard: 'Сложные', forgotten: 'Забытые', favorites: 'Избранное',
  learned: 'Изученное', new: 'Новые слова', letters: 'Буквы',
};

function keysFor(mode: Mode): string[] {
  const s = getState();
  const e = Object.entries(s.srs);
  switch (mode) {
    case 'due': return e.filter(([, it]) => isDue(it)).sort((a, b) => a[1].due - b[1].due).map(([k]) => k);
    case 'mistakes': return s.mistakes.map((m) => m.key);
    case 'hard': return e.filter(([, it]) => isHard(it)).map(([k]) => k);
    case 'forgotten': return e.filter(([, it]) => isForgotten(it)).map(([k]) => k);
    case 'learned': return e.filter(([, it]) => isLearned(it)).map(([k]) => k);
    case 'favorites': return s.favorites.map((id) => 'W:' + id);
    case 'new': return words.filter((w) => !s.srs['W:' + w.id]).slice(0, 10).map((w) => 'W:' + w.id);
    case 'letters': {
      const ll = learnedLetters(s.lessons);
      return (ll.length ? ll : letters.slice(0, 6)).map((l) => 'L:' + l.char);
    }
  }
}

export function Practice() {
  const s = useStore((x) => x);
  const counts: Record<Mode, number> = useMemo(() => Object.fromEntries((Object.keys(TITLES) as Mode[]).map((m) => [m, keysFor(m).length])) as any, [s]);
  const tiles: { mode: Mode; icon: string; sub: string }[] = [
    { mode: 'due', icon: 'refresh', sub: 'по алгоритму интервалов' },
    { mode: 'mistakes', icon: 'x', sub: 'последние ошибки' },
    { mode: 'hard', icon: 'flame', sub: 'часто путаете' },
    { mode: 'forgotten', icon: 'eye', sub: 'были выучены, но забылись' },
    { mode: 'favorites', icon: 'heart', sub: 'слова со звёздочкой' },
    { mode: 'learned', icon: 'check', sub: 'закрепить выученное' },
    { mode: 'new', icon: 'star', sub: '10 слов из словаря' },
    { mode: 'letters', icon: 'alphabet', sub: 'изученные буквы' },
  ];
  return (
    <div>
      <PageHead title="Практика" ar="تَدْرِيب" sub="Повторение по алгоритму SM-2: элемент возвращается, когда вы начинаете его забывать." />
      <div className="grid grid-2">
        {tiles.map((t) => (
          <button key={t.mode} className="card" style={{ textAlign: 'left', cursor: counts[t.mode] ? 'pointer' : 'default', opacity: counts[t.mode] ? 1 : 0.55 }}
            disabled={!counts[t.mode]} onClick={() => navigate('/review/' + t.mode)}>
            <div className="row"><Icon name={t.icon} /><b>{TITLES[t.mode]}</b><span className="spacer" /><span className={'chip' + (t.mode === 'due' && counts.due ? ' chip-gold' : '')}>{counts[t.mode]}</span></div>
            <div className="small muted" style={{ marginTop: 6 }}>{t.sub}</div>
          </button>
        ))}
      </div>
      <div className="grid grid-2 section">
        <Link to="/practice/cards" className="card" style={{ textDecoration: 'none', color: 'inherit' }}>
          <div className="row"><Icon name="layers" /><b>Карточки</b></div>
          <div className="small muted" style={{ marginTop: 6 }}>Слово → вспомни перевод → оцени себя</div>
        </Link>
        <Link to="/practice/speak" className="card" style={{ textDecoration: 'none', color: 'inherit' }}>
          <div className="row"><Icon name="mic" /><b>Послушай и повтори</b></div>
          <div className="small muted" style={{ marginTop: 6 }}>Запиши себя и сравни с образцом</div>
        </Link>
      </div>
    </div>
  );
}

export function ReviewSession({ mode }: { mode: Mode }) {
  const [seed, setSeed] = useState(0);
  const exs = useMemo(() => {
    const keys = shuffle(keysFor(mode)).slice(0, 15);
    return keys.map((k) => {
      if (k.startsWith('L:')) { const l = letters.find((x) => 'L:' + x.char === k); return l ? letterReview(l) : null; }
      return exerciseForKey(k);
    }).filter(Boolean) as Exercise[];
  }, [mode, seed]);
  const [i, setI] = useState(0);
  const [right, setRight] = useState(0);
  useEffect(() => { setI(0); setRight(0); }, [exs]);
  if (!TITLES[mode]) return <div className="empty">Неизвестный режим.</div>;
  if (!exs.length) return <div><PageHead title={TITLES[mode]} backTo="/practice" /><div className="empty">Здесь пока пусто. Пройдите урок — и элементы появятся.</div></div>;
  if (i >= exs.length) return (
    <div className="lesson-shell" style={{ textAlign: 'center', paddingTop: 30 }}>
      <div style={{ fontSize: 52 }}>✨</div>
      <h1>Повторение завершено</h1>
      <p className="muted">Верно с первой попытки: {right} из {exs.length}</p>
      <div className="stack" style={{ marginTop: 16 }}>
        <button className="btn btn-primary" onClick={() => setSeed((x) => x + 1)}>Ещё раз</button>
        <Link to="/practice" className="btn">К практике</Link>
      </div>
    </div>
  );
  const ex = exs[i];
  return (
    <div className="lesson-shell">
      <div className="lesson-top">
        <button className="btn btn-icon btn-ghost" aria-label="Закрыть" onClick={() => navigate('/practice')}><Icon name="x" /></button>
        <Progress value={i / exs.length} />
        <span className="small muted">{i + 1}/{exs.length}</span>
      </div>
      <div className="small muted" style={{ marginBottom: 10 }}>{TITLES[mode]}</div>
      <ExercisePlayer key={i} ex={ex} onAnswer={(ok) => { if (ex.srsKey) grade(ex.srsKey, ok ? 4 : 1, ex.label); if (ok) { setRight((r) => r + 1); addXp(2); } }} onNext={() => setI(i + 1)} />
    </div>
  );
}

export function Flashcards() {
  const s = useStore((x) => x);
  const deck = useMemo(() => {
    const due = Object.entries(s.srs).filter(([k, it]) => k.startsWith('W:') && isDue(it)).map(([k]) => wordById[k.slice(2)]).filter(Boolean);
    const fresh = words.filter((w) => !s.srs['W:' + w.id]);
    return [...due, ...sample(fresh, Math.max(0, 15 - due.length))].slice(0, 15);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);
  const [i, setI] = useState(0);
  const [open, setOpen] = useState(false);
  if (i >= deck.length) return <div className="lesson-shell" style={{ textAlign: 'center', paddingTop: 30 }}><h1>Колода пройдена</h1><Link to="/practice" className="btn btn-primary">К практике</Link></div>;
  const w = deck[i];
  const rate = (q: number) => { grade('W:' + w.id, q, `${w.ar} — ${w.ru}`); if (q >= 3) addXp(1); setOpen(false); setI(i + 1); };
  return (
    <div className="lesson-shell">
      <div className="lesson-top">
        <button className="btn btn-icon btn-ghost" aria-label="Закрыть" onClick={() => navigate('/practice')}><Icon name="x" /></button>
        <Progress value={i / deck.length} /><span className="small muted">{i + 1}/{deck.length}</span>
      </div>
      <div className="card big-glyph" style={{ minHeight: 260, display: 'flex', flexDirection: 'column', justifyContent: 'center', alignItems: 'center' }}>
        <span className="ar ar-xl" lang="ar">{w.ar}</span>
        <AudioButton text={w.ar} />
        {open && <div className="step" style={{ marginTop: 12 }}><div className="translit lat">{w.tr}</div><h2 style={{ marginTop: 6 }}>{w.ru}</h2></div>}
      </div>
      {!open ? (
        <button className="btn btn-primary btn-block" style={{ marginTop: 16 }} onClick={() => setOpen(true)}>Показать ответ</button>
      ) : (
        <div className="grid" style={{ gridTemplateColumns: 'repeat(4,1fr)', marginTop: 16 }}>
          <button className="btn" onClick={() => rate(1)}>Не помню</button>
          <button className="btn" onClick={() => rate(3)}>Трудно</button>
          <button className="btn btn-primary" onClick={() => rate(4)}>Помню</button>
          <button className="btn" onClick={() => rate(5)}>Легко</button>
        </div>
      )}
    </div>
  );
}

/** «Послушай и повтори»: запись остаётся только в памяти браузера и никуда не отправляется. */
export function Speak() {
  const [w, setW] = useState(() => sample(words.filter((x) => x.pos !== 'phr'), 1)[0]);
  const [rec, setRec] = useState<'idle' | 'rec' | 'done' | 'denied' | 'unsupported'>(typeof MediaRecorder === 'undefined' ? 'unsupported' : 'idle');
  const [url, setUrl] = useState<string | null>(null);
  const mr = useRef<MediaRecorder | null>(null);
  useEffect(() => () => { if (url) URL.revokeObjectURL(url); }, [url]);

  const start = async () => {
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ audio: true });
      const m = new MediaRecorder(stream);
      const chunks: Blob[] = [];
      m.ondataavailable = (e) => chunks.push(e.data);
      m.onstop = () => {
        stream.getTracks().forEach((t) => t.stop());
        if (url) URL.revokeObjectURL(url);
        setUrl(URL.createObjectURL(new Blob(chunks, { type: m.mimeType })));
        setRec('done');
      };
      m.start();
      mr.current = m;
      setRec('rec');
      setTimeout(() => m.state === 'recording' && m.stop(), 8000);
    } catch {
      setRec('denied');
    }
  };
  const stopRec = () => mr.current?.state === 'recording' && mr.current.stop();
  const nextWord = () => { setW(sample(words.filter((x) => x.pos !== 'phr'), 1)[0]); setUrl(null); setRec(typeof MediaRecorder === 'undefined' ? 'unsupported' : 'idle'); };

  return (
    <div className="lesson-shell">
      <PageHead title="Послушай и повтори" backTo="/practice" sub="1) прослушай образец · 2) запиши себя · 3) сравни · 4) повтори" />
      <div className="card big-glyph">
        <Ar ar={w.ar} tr={w.tr} size="xl" />
        <div className="muted">{w.ru}</div>
        <div className="row" style={{ justifyContent: 'center', marginTop: 10 }}>
          <AudioButton text={w.ar} size="lg" label="Образец" /><AudioButton text={w.ar} slow />
        </div>
      </div>
      <div className="stack" style={{ marginTop: 16 }}>
        {rec === 'unsupported' && <p className="notice">Этот браузер не поддерживает запись звука.</p>}
        {rec === 'denied' && <p className="notice">Нет доступа к микрофону. Разрешите его в настройках браузера. Во встроенном просмотрщике Claude микрофон недоступен — откройте установленную версию DALIA.</p>}
        {rec !== 'rec' && rec !== 'unsupported' && <button className="btn btn-primary" onClick={start}><Icon name="mic" /> {url ? 'Записать заново' : 'Записать себя'}</button>}
        {rec === 'rec' && <button className="btn btn-danger" onClick={stopRec}><Icon name="stop" /> Остановить запись</button>}
        {url && (
          <div className="card">
            <div className="small muted" style={{ marginBottom: 6 }}>Ваша запись</div>
            <audio src={url} controls style={{ width: '100%' }} />
            <button className="btn btn-block" style={{ marginTop: 10 }} onClick={() => play(w.ar)}>Ещё раз прослушать образец</button>
          </div>
        )}
        <button className="btn btn-ghost" onClick={nextWord}>Другое слово →</button>
      </div>
      <p className="small muted" style={{ marginTop: 12 }}>Запись хранится только в памяти этой страницы и никуда не отправляется. Приложение не оценивает произношение автоматически: сравните сами, а правильность махариджей проверяйте у преподавателя.</p>
      <AudioNote />
    </div>
  );
}
