// Quran Reader: «Мой путь к Корану», библиотека 114 сур, чтение, закладки, заучивание, «Понимай Коран».
import { QuranPlayer } from '../components/QuranPlayer';
import { useRecitation, reciterById, playQuran, stopRecitation } from '../lib/recitation';
import { useMemo, useState, useEffect } from 'react';
import { quran, suraMeta, quranComUrl, qwords, tjExamplesBySura, tajweed, suraTitle } from '../lib/content';
import { useSura, kulievUrl } from '../lib/quranText';
import { useStore, toggleBookmark, toggleFavAyah, setLastRead, completeLesson } from '../lib/store';
import { latToRu, shuffle, sample } from '../lib/arabic';
import { qwordMeaning, qwordFind, ayahRead } from '../engine/courses';
import type { Exercise } from '../engine/exercises';
import { Link, navigate } from '../lib/router';
import { PageHead } from '../components/Layout';
import { QuizRunner } from '../components/QuizRunner';
import { AyahText } from '../components/Ayah';
import { Icon } from '../components/Icon';

const PATH_SURAS = [1, 112, 113, 114, 108, 103, 110, 109, 107, 97, 111, 106, 105, 104];
const title = (n: number) => suraTitle(n);

const STAGES = [
  { id: 'qp-1', title: 'Слова из Корана', text: 'Ключевые слова коротких сур и их значение в аяте.' },
  { id: 'qp-2', title: 'Слово внутри аята', text: 'Найдите знакомое слово в настоящем аяте.' },
  { id: 'qp-3', title: 'Короткие аяты', text: 'Прочитайте короткий аят и выберите верное чтение.' },
  { id: 'qp-4', title: 'Полные аяты', text: 'То же для длинных аятов.' },
  { id: 'qp-5', title: 'Короткие суры', text: 'Читаем суры целиком: Аль-Фатиха, Аль-Ихляс, Аль-Фаляк, Ан-Нас и другие.' },
  { id: 'qp-6', title: 'Чтение с подсказками', text: 'Читайте сами; транслитерация открывается нажатием.' },
  { id: 'qp-7', title: 'Без подсказок и заучивание', text: 'Только арабский текст; режим заучивания скрывает слова.' },
];

function stageExercises(id: string): Exercise[] {
  const ws = qwords.words;
  if (id === 'qp-1') return sample(ws, 10).map((w) => qwordMeaning(w));
  if (id === 'qp-2') return sample(ws, 10).map((w) => qwordFind(w)).filter(Boolean) as Exercise[];
  const refs = PATH_SURAS.flatMap((s) => quran.suras[s].ayat.map((t, i) => ({ s, a: i + 1, n: t.split(' ').length })));
  if (id === 'qp-3') return sample(refs.filter((r) => r.n <= 4), 8).map((r) => ayahRead(r.s, r.a)).filter(Boolean) as Exercise[];
  if (id === 'qp-4') return sample(refs.filter((r) => r.n > 4), 8).map((r) => ayahRead(r.s, r.a)).filter(Boolean) as Exercise[];
  return [];
}

export function QuranHome() {
  const [tab, setTab] = useState<'path' | 'all' | 'marks' | 'words'>('path');
  const s = useStore((x) => x);
  return (
    <div>
      <PageHead title="Коран" ar="الْقُرْآن الْكَرِيم" />
      {s.lastRead && (
        <Link to={`/quran/${s.lastRead.s}?a=${s.lastRead.a}`} className="card row" style={{ textDecoration: 'none', color: 'inherit', marginBottom: 14 }}>
          <Icon name="quran" /><div><b>Продолжить чтение</b><div className="small muted">{title(s.lastRead.s)}, аят {s.lastRead.a}</div></div><span className="spacer" /><Icon name="chevron" />
        </Link>
      )}
      <div className="seg tabs-grid" style={{ marginBottom: 16 }}>
        <button className={tab === 'path' ? 'on' : ''} onClick={() => setTab('path')}>Мой путь</button>
        <button className={tab === 'all' ? 'on' : ''} onClick={() => setTab('all')}>Все суры</button>
        <button className={tab === 'marks' ? 'on' : ''} onClick={() => setTab('marks')}>Закладки</button>
        <button className={tab === 'words' ? 'on' : ''} onClick={() => setTab('words')}>Понимай Коран</button>
      </div>
      {tab === 'path' && <Path />}
      {tab === 'all' && <AllSuras />}
      {tab === 'marks' && <Marks />}
      {tab === 'words' && <Words />}
      <SourceNote />
    </div>
  );
}

function SourceNote() {
  return (
    <div className="card section small muted">
      <b style={{ color: 'var(--text)' }}>Источники.</b> {quran.source.text}. {quran.source.license}. {quran.source.translation} {quran.source.verification}
      {' '}Аудио: в приложении записи чтецов не хранятся — каждая сура и аят открываются на Quran.com, где можно выбрать чтеца (аль-Хусари, аль-Миншави, аль-Афаси, Абдульбасит и других). Перевод Э. Кулиева охраняется авторским правом, поэтому он не встроен, а открывается по ссылке «Кулиев ↗» на Quran.com.
    </div>
  );
}

function Path() {
  const done = useStore((s) => s.lessons);
  return (
    <div>
      <div className="row" style={{ alignItems: 'baseline' }}><h2 style={{ margin: 0 }}>Мой путь к Корану</h2><span className="ar muted" lang="ar">رِحْلَتِي مَعَ الْقُرْآن</span></div>
      <p className="muted small">Сначала пройдите программу чтения (буквы → огласовки → правила) и основы таджвида — тогда этот путь пойдёт легко.</p>
      <div className="roadmap">
        {STAGES.map((st, i) => (
          <div key={st.id}>
            {i > 0 && <div className="node-line" />}
            <Link to={i < 4 ? `/quran/path/${st.id}` : i === 4 ? '/quran/path/suras' : `/quran/1?mode=${i === 5 ? 'hints' : 'memorize'}`} className={'node' + (done[st.id]?.done ? ' done' : '')}>
              <div className="node-icon">{done[st.id]?.done ? <Icon name="check" /> : <span style={{ fontFamily: 'var(--font-ui)', fontSize: '1.1rem' }}>{i + 1}</span>}</div>
              <div className="node-body"><b>{st.title}</b><span>{st.text}</span></div>
              <Icon name="chevron" size={18} />
            </Link>
          </div>
        ))}
      </div>
    </div>
  );
}

export function PathStage({ id }: { id: string }) {
  if (id === 'suras') {
    return (
      <div>
        <PageHead title="Короткие суры" backTo="/quran" sub="Начните с Аль-Фатихи и сур 30-го джуза." />
        <div className="card" style={{ padding: 6 }}>{PATH_SURAS.map((n) => <SuraRow key={n} n={n} />)}</div>
      </div>
    );
  }
  const st = STAGES.find((x) => x.id === id);
  if (!st) return <div className="empty">Этап не найден.</div>;
  return (
    <div className="lesson-shell">
      <PageHead title={st.title} backTo="/quran" sub={st.text} />
      <QuizRunner make={() => stageExercises(id)} lessonId={id} onExit={() => navigate('/quran')} />
    </div>
  );
}

function SuraRow({ n }: { n: number }) {
  const m = suraMeta(n);
  const embedded = !!quran.suras[String(n)];
  const inner = (
    <>
      <div className="sura-num">{n}</div>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div style={{ fontWeight: 600 }}>{title(n)}</div>
        <div className="small muted">{m[3]} аятов · {m[4] === 'M' ? 'мекканская' : 'мединская'}{embedded ? ' · с транслитерацией' : ''}</div>
      </div>
      <span className="ar" lang="ar" style={{ fontSize: '1.3rem' }}>{m[1].replace(/^سُورَةُ /, '')}</span>
    </>
  );
  return <Link to={'/quran/' + n} className="sura-row">{inner}</Link>;
}

function AllSuras() {
  const [q, setQ] = useState('');
  const [juz30, setJuz30] = useState(false);
  const list = quran.list.filter(([n, ar, en]) => (!juz30 || n >= 78) && (!q || String(n) === q.trim() || en.toLowerCase().includes(q.toLowerCase()) || ar.includes(q) || title(n).toLowerCase().includes(q.toLowerCase())));

  return (
    <div>
      <p className="small muted">Все 114 сур, 6236 аятов — текст Tanzil (Усмани), сверенный с источником, и перевод смыслов Саблукова. У {Object.keys(quran.suras).length} сур пути к Корану есть учебная транслитерация.</p>
      <div className="row" style={{ marginBottom: 10 }}>
        <input type="search" placeholder="Номер или название суры" value={q} onChange={(e) => setQ(e.target.value)} style={{ flex: 1 }} aria-label="Поиск суры" />
        <button className={'btn' + (juz30 ? ' btn-primary' : '')} onClick={() => setJuz30((x) => !x)}>30-й джуз</button>
      </div>
      <div className="card" style={{ padding: 6 }}>{list.map(([n]) => <SuraRow key={n} n={n} />)}</div>
    </div>
  );
}

function Marks() {
  const s = useStore((x) => x);
  const items = [...new Set([...s.bookmarks, ...s.favAyat])];
  if (!items.length) return <div className="empty">Закладок пока нет. В режиме чтения нажмите «Закладка» или «Избранное» у аята.</div>;
  return (
    <div className="stack">
      {items.map((ref) => {
        const [sn, an] = ref.split(':').map(Number);
        return <MarkCard key={ref} sn={sn} an={an} fav={s.favAyat.includes(ref)} bm={s.bookmarks.includes(ref)} />;
      })}
    </div>
  );
}

function MarkCard({ sn, an, fav, bm }: { sn: number; an: number; fav: boolean; bm: boolean }) {
  const { data } = useSura(sn);
  return (
    <Link to={`/quran/${sn}?a=${an}`} className="card" style={{ textDecoration: 'none', color: 'inherit' }}>
      <div className="row small muted"><span>{title(sn)} {sn}:{an}</span><span className="spacer" />{fav && <Icon name="heart" size={16} fill />}{bm && <Icon name="star" size={16} fill />}</div>
      <div className="mushaf" style={{ fontSize: 'calc(1.5rem * var(--ar-scale))' }} lang="ar">{data ? data.ayat[an - 1] : '…'}</div>
    </Link>
  );
}

function Words() {
  return (
    <div>
      <div className="row" style={{ alignItems: 'baseline' }}><h2 style={{ margin: 0 }}>Понимай Коран</h2><span className="ar muted" lang="ar">افْهَمِ الْقُرْآن</span></div>
      <p className="small muted">{qwords.note}</p>
      <div className="row" style={{ marginBottom: 10 }}>
        <Link to="/quran/path/qp-1" className="btn btn-primary">Тренировать значения</Link>
        <Link to="/quran/path/qp-2" className="btn">Найти слово в аяте</Link>
      </div>
      <div className="card" style={{ padding: 6 }}>
        {qwords.words.map((w) => (
          <Link key={w.id} to={`/quran/${w.s}?a=${w.a}`} className="row" style={{ padding: '9px 10px', borderBottom: '1px solid var(--border)', textDecoration: 'none', color: 'inherit' }}>
            <div style={{ flex: 1 }}><div style={{ fontWeight: 600 }}>{w.ru}</div><div className="small muted">корень {w.root} · {w.s}:{w.a} · <span className="translit lat">{w.tr}</span></div></div>
            <span className="ar ar-sm" lang="ar">{w.ar}</span>
          </Link>
        ))}
      </div>
    </div>
  );
}

// ---------------- Чтение суры ----------------
export function SuraReader({ n, query }: { n: number; query: string }) {
  const params = new URLSearchParams(query);
  const initialMode = params.get('mode');
  const focusAyah = Number(params.get('a')) || 0;
  const { status, data: t, retry } = useSura(n);
  const meta = suraMeta(n);
  const st = useStore((x) => x);
  const [showTr, setShowTr] = useState(initialMode !== 'memorize' && initialMode !== 'hints');
  const [showRu, setShowRu] = useState(initialMode !== 'memorize');
  const [focus, setFocus] = useState(false);
  const [memorize, setMemorize] = useState(initialMode === 'memorize');
  const [hidePct, setHidePct] = useState(50);
  const [tj, setTj] = useState(false);
  const [peek, setPeek] = useState<Record<number, boolean>>({});
  const [active, setActive] = useState(focusAyah || 1);
  const marks = useMemo(() => tjExamplesBySura(n), [n]);
  const rec = useRecitation();
  const reciter = reciterById(st.settings.reciter);
  const byAyah = reciter.mode === 'ayah';
  // Подсвеченный чтецом аят держим в поле зрения.
  useEffect(() => {
    if (rec.sura === n && rec.ayah && rec.status === 'playing') {
      const el = document.getElementById('ayah-' + rec.ayah);
      if (el) {
        // Учитываем закреплённую панель сверху и мини-плеер снизу.
        const bar = document.querySelector('.reader-bar');
        const top = bar && getComputedStyle(bar).position === 'sticky' ? bar.getBoundingClientRect().bottom + 8 : 80;
        const b = el.getBoundingClientRect();
        if (b.top < top || b.bottom > window.innerHeight - 140) window.scrollTo({ top: window.scrollY + b.top - top - 12, behavior: 'smooth' });
      }
    }
  }, [rec.ayah, rec.status, rec.sura, n]);

  useEffect(() => {
    if (focusAyah) setTimeout(() => document.getElementById('ayah-' + focusAyah)?.scrollIntoView({ block: 'center' }), 100);
  }, [focusAyah, n]);
  useEffect(() => {
    if (initialMode === 'hints') completeLesson('qp-6', 100);
    if (initialMode === 'memorize') completeLesson('qp-7', 100);
  }, [initialMode]);

  if (!meta) return <div className="empty">Сура не найдена.</div>;
  if (!t) {
    return (
      <div>
        <PageHead title={`${title(n)}`} ar={meta[1]} backTo="/quran" sub={`Сура ${n} · ${meta[3]} аятов`} />
        <div className="card">
          {status === 'loading' ? <p>Загружаем текст Корана (один раз, около 1,5 МБ)…</p> : (
            <>
              <p>Не удалось загрузить текст. Проверьте интернет и попробуйте снова — после первой загрузки текст сохраняется.</p>
              <div className="row"><button className="btn btn-primary" onClick={retry}>Повторить</button><a className="btn" href={quranComUrl(n)} target="_blank" rel="noreferrer">Открыть на Quran.com ↗</a></div>
            </>
          )}
        </div>
      </div>
    );
  }
  const prev = n > 1 ? n - 1 : undefined;
  const next = n < 114 ? n + 1 : undefined;
  const hasTr = !!t.tr;
  const tl = (s: string) => (st.settings.translit === 'ru' ? latToRu(s) : s);

  return (
    <div style={{ maxWidth: 820, margin: '0 auto' }}>
      <PageHead title={`${title(n)}`} ar={meta[1]} backTo="/quran" sub={`Сура ${n} · ${meta[3]} аятов · ${meta[4] === 'M' ? 'мекканская' : 'мединская'}`} />
      <div className="reader-bar">
        <div className="seg reader-seg" role="group" aria-label="Режим чтения">
          {hasTr && <button className={showTr ? 'on' : ''} aria-pressed={showTr} onClick={() => setShowTr(!showTr)}>Транслитерация</button>}
          <button className={showRu ? 'on' : ''} aria-pressed={showRu} onClick={() => setShowRu(!showRu)}>Перевод</button>
          {marks.length > 0 && <button className={tj ? 'on' : ''} aria-pressed={tj} onClick={() => setTj(!tj)}>Таджвид</button>}
          <button className={focus ? 'on' : ''} aria-pressed={focus} onClick={() => setFocus(!focus)}>Фокус</button>
          <button className={memorize ? 'on' : ''} aria-pressed={memorize} onClick={() => setMemorize(!memorize)}>Заучивание</button>
        </div>
        <div className="reader-links">
          <a className="btn small" href={kulievUrl(n)} target="_blank" rel="noreferrer">Перевод Кулиева</a>
          <a className="btn small" href={quranComUrl(n)} target="_blank" rel="noreferrer">Quran.com ↗</a>
        </div>
        <QuranPlayer sura={n} start={active} ayahTotal={t.ayat.length} />
        {memorize && (
          <div className="reader-sub">
            <span className="small">Скрыть слова:</span>
            <div className="seg">{[25, 50, 75, 100].map((p) => <button key={p} className={hidePct === p ? 'on' : ''} onClick={() => setHidePct(p)}>{p}%</button>)}</div>
            <span className="small muted">Нажмите на скрытое слово, чтобы проверить себя.</span>
          </div>
        )}
        {tj && <p className="reader-sub small muted">Подсвечены учебные примеры из курса таджвида ({marks.length}).</p>}
      </div>

      {!hasTr && <p className="small muted reader-note">Для этой суры пока нет учебной транслитерации — читайте по арабскому тексту и сверяйтесь с чтецом.</p>}

      <div className="card reader-card">
        {t.bismillah && (
          <div className="bismillah" lang="ar">
            {t.bismillah}
            {showTr && hasTr && <div className="tr">{tl(quran.bismillahTr)}</div>}
          </div>
        )}
        {t.ayat.map((a, i) => {
          const num = i + 1;
          const ref = `${n}:${num}`;
          const words = a.split(' ').length;
          const hideFrom = memorize ? Math.max(0, Math.round(words * (1 - hidePct / 100))) : undefined;
          const bm = st.bookmarks.includes(ref), fav = st.favAyat.includes(ref);
          const here = st.lastRead?.s === n && st.lastRead?.a === num;
          const sounding = rec.sura === n && rec.ayah === num && rec.status !== 'idle' && rec.status !== 'error';
          const playingHere = sounding && rec.status === 'playing';
          const loadingHere = sounding && rec.status === 'loading';
          return (
            <div key={i} id={'ayah-' + num} className={'ayah' + (sounding ? ' sounding' : '') + (focus && active !== num && !sounding ? ' focus-dim' : '')} onClick={() => setActive(num)}>
              <div className="ayah-head">
                <span className="ayah-num" aria-label={'Аят ' + num}>{num}</span>
                <div className="ayah-tools">
                  <button className={'tool' + (bm ? ' on' : '')} title="Закладка" aria-label="Закладка" aria-pressed={bm} onClick={(e) => { e.stopPropagation(); toggleBookmark(ref); }}><Icon name="star" size={17} fill={bm} /></button>
                  <button className={'tool' + (fav ? ' on' : '')} title="Избранное" aria-label="Избранное" aria-pressed={fav} onClick={(e) => { e.stopPropagation(); toggleFavAyah(ref); }}><Icon name="heart" size={17} fill={fav} /></button>
                  <button className={'tool' + (here ? ' on' : '')} title="Здесь остановился" aria-label="Здесь остановился" aria-pressed={here} onClick={(e) => { e.stopPropagation(); setLastRead(n, num); }}><Icon name="pin" size={17} /></button>
                  {byAyah ? (
                    <button className={'tool' + (playingHere ? ' on' : '')} title={playingHere ? 'Остановить' : 'Слушать аят'} aria-label={playingHere ? 'Остановить' : 'Слушать аят'}
                      onClick={(e) => { e.stopPropagation(); if (loadingHere) return; setActive(num); playingHere ? stopRecitation() : playQuran(reciter.id, n, { from: num, single: true, repeat: st.settings.ayahRepeat, rate: st.settings.quranRate }); }}>
                      {loadingHere ? <span className="spinner" aria-hidden="true" /> : <Icon name={playingHere ? 'stop' : 'volume'} size={17} />}
                    </button>
                  ) : (
                    <a className="tool" title="Слушать аят на Quran.com" aria-label="Слушать аят" href={quranComUrl(n, num)} target="_blank" rel="noreferrer" onClick={(e) => e.stopPropagation()}><Icon name="volume" size={17} /></a>
                  )}
                  <a className="tool tool-text" title="Перевод Кулиева на Quran.com" href={kulievUrl(n, num)} target="_blank" rel="noreferrer" onClick={(e) => e.stopPropagation()}>Кулиев</a>
                </div>
              </div>
              <div className="mushaf" lang="ar">
                <AyahText text={a} hideFrom={hideFrom} marks={tj ? marks.filter((m) => m.a === num).map((m) => ({ frag: m.frag, color: tajweed.colors[m.rule] || '#1e5b47', title: m.note })) : []} />
              </div>
              {hasTr && showTr && <div className="tr">{tl(t.tr![i])}</div>}
              {hasTr && !showTr && !memorize && (
                <button className="peek" onClick={(e) => { e.stopPropagation(); setPeek((p) => ({ ...p, [num]: !p[num] })); }}>
                  {peek[num] ? <span className="tr">{tl(t.tr![i])}</span> : 'Показать транслитерацию'}
                </button>
              )}
              {showRu && <div className="ru">{t.ru[i]}</div>}
            </div>
          );
        })}
      </div>
      <div className="row section" style={{ justifyContent: 'space-between' }}>
        {prev ? <Link to={'/quran/' + prev} className="btn">← {title(prev)}</Link> : <span />}
        {next ? <Link to={'/quran/' + next} className="btn">{title(next)} →</Link> : <span />}
      </div>
      <p className="small muted section">Перевод смыслов — Г. С. Саблуков (1878): это перевод смыслов, а не сам Коран; язык XIX века. Перевод Э. Кулиева — по ссылке на Quran.com (он охраняется авторским правом и в приложение не встроен). Транслитерация — учебная подсказка; читайте по арабскому тексту и сверяйтесь с чтецом. Аудио — записи чтецов с сервиса alquran.cloud (cdn.islamic.network); записи принадлежат чтецам, используются в учебных целях.</p>
    </div>
  );
}


export { shuffle };
