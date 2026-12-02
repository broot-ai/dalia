// Курсы таджвида и грамматики.
import { useState } from 'react';
import { tajweed, tjById, grammar, grById, quranComUrl, suraMeta, type TjExample , suraTitle } from '../lib/content';
import { tajweedQuiz, grammarQuiz } from '../engine/courses';
import { useStore } from '../lib/store';
import { Link } from '../lib/router';
import { PageHead } from '../components/Layout';
import { QuizRunner } from '../components/QuizRunner';
import { AyahText } from '../components/Ayah';
import { Rich } from '../components/Rich';
import { Ar } from '../components/Ar';
import { AudioButton } from '../components/Audio';
import { Icon } from '../components/Icon';
import { quran } from '../lib/content';

function CourseList({ items, base, prefix }: { items: { id: string; title: string; titleAr: string; icon: string; sub?: string }[]; base: string; prefix?: string }) {
  const done = useStore((s) => s.lessons);
  return (
    <div className="roadmap">
      {items.map((l, idx) => (
        <div key={l.id}>
          {idx > 0 && <div className="node-line" />}
          <Link to={`${base}/${l.id}`} className={'node' + (done[l.id]?.done ? ' done' : '')}>
            <div className="node-icon" lang="ar">{done[l.id]?.done ? <Icon name="check" /> : <span>{/^[ً-ْٓۖ-ۭ]$/.test(l.icon) ? 'ـ' + l.icon : l.icon}</span>}</div>
            <div className="node-body"><b>{prefix ? prefix + (idx + 1) + '. ' : ''}{l.title}</b><span className="ar" lang="ar" style={{ fontSize: '1rem' }}>{l.titleAr}</span>{l.sub && <span> · {l.sub}</span>}</div>
            <Icon name="chevron" size={18} />
          </Link>
        </div>
      ))}
    </div>
  );
}

// ---------------- Таджвид ----------------
export function TajweedIndex() {
  return (
    <div>
      <PageHead title="Таджвид" ar="التَّجْوِيد" sub={`Правила чтения Корана. Чтение: ${tajweed.riwaya}. Все примеры — из аятов, с номером суры и аята.`} />
      <p className="notice">{tajweed.disclaimer}</p>
      <div style={{ marginTop: 16 }}>
        <CourseList base="/tajweed" items={tajweed.lessons.map((l) => ({ ...l, sub: l.examples ? `${l.examples.length} примеров` : 'введение' }))} />
      </div>
    </div>
  );
}

export function TajweedExample({ e }: { e: TjExample }) {
  const t = quran.suras[e.s];
  const ayah = t.ayat[e.a - 1];
  const color = tajweed.colors[e.rule] || 'var(--accent)';
  return (
    <div className="card" style={{ padding: 14 }}>
      <div className="mushaf" style={{ fontSize: 'calc(1.7rem * var(--ar-scale))' }} lang="ar">
        <AyahText text={ayah} marks={[{ frag: e.frag, color }]} /> <span className="ayah-num">{e.a}</span>
      </div>
      <p className="small" style={{ margin: '6px 0' }}><span className="tj" style={{ color, background: color + '1f', fontFamily: 'var(--font-ar)', fontSize: '1.2em' }} lang="ar">{e.frag}</span> — <Rich>{e.note}</Rich></p>
      <div className="row small muted">
        <span>Сура {suraTitle(e.s)} ({e.s}), аят {e.a}</span>
        <span className="spacer" />
        <Link to={`/quran/${e.s}`} className="ext-link">Открыть суру</Link>
        <a className="ext-link" href={quranComUrl(e.s, e.a)} target="_blank" rel="noreferrer">Слушать чтеца на Quran.com ↗</a>
      </div>
    </div>
  );
}

export function TajweedLesson({ id }: { id: string }) {
  const l = tjById[id];
  const [mode, setMode] = useState<'learn' | 'test'>('learn');
  if (!l) return <div className="empty">Урок не найден.</div>;
  const idx = tajweed.lessons.indexOf(l);
  const next = tajweed.lessons[idx + 1];
  return (
    <div className="lesson-shell" style={{ maxWidth: 760 }}>
      <PageHead title={l.title} ar={l.titleAr} backTo="/tajweed" />
      <div className="seg" style={{ marginBottom: 14 }}>
        <button className={mode === 'learn' ? 'on' : ''} onClick={() => setMode('learn')}>Изучение</button>
        <button className={mode === 'test' ? 'on' : ''} onClick={() => setMode('test')}>Проверка</button>
      </div>
      {mode === 'learn' ? (
        <>
          {l.sections.map((s) => (
            <div key={s.title} className="card"><h3>{s.title}</h3><p style={{ margin: 0 }}><Rich>{s.text}</Rich></p></div>
          ))}
          {l.examples && <h2 className="section">Примеры из Корана</h2>}
          <div className="stack">{(l.examples || []).map((e, i) => <TajweedExample key={i} e={e} />)}</div>
          <p className="small muted section">Цветовая разметка — учебная и в тексте Корана отсутствует. Прослушайте каждый пример у чтеца и повторите вслух.</p>
          <div className="row section">
            <button className="btn btn-primary" onClick={() => setMode('test')}>Проверить себя</button>
            {next && <Link to={'/tajweed/' + next.id} className="btn">Дальше: {next.title}</Link>}
          </div>
        </>
      ) : (
        <QuizRunner make={() => tajweedQuiz(l)} lessonId={l.id} onExit={() => setMode('learn')} title={l.title} />
      )}
    </div>
  );
}

// ---------------- Грамматика ----------------
export function GrammarIndex() {
  const nahw = grammar.lessons.filter((l) => l.track === 'nahw');
  const sarf = grammar.lessons.filter((l) => l.track === 'sarf');
  return (
    <div>
      <PageHead title="Грамматика" ar="النَّحْو وَالصَّرْف" sub="Нахв — синтаксис и падежи. Сарф — формы слов и глаголов. Можно идти по порядку или открыть нужную тему." />
      <p className="small muted">{grammar.note}</p>
      <h2 className="section">Нахв — النحو</h2>
      <CourseList base="/grammar" items={nahw} />
      <h2 className="section">Сарф — الصرف</h2>
      <CourseList base="/grammar" items={sarf} />
    </div>
  );
}

export function GrammarLesson({ id }: { id: string }) {
  const l = grById[id];
  const [mode, setMode] = useState<'learn' | 'test'>('learn');
  if (!l) return <div className="empty">Урок не найден.</div>;
  const idx = grammar.lessons.indexOf(l);
  const next = grammar.lessons[idx + 1];
  const arCols = l.table ? l.table.head.map((_, c) => l.table!.rows.some((r) => /[؀-ۿ]/.test(r[c]) && !/[a-zа-я]/i.test(r[c]))) : [];
  const trCol = l.table ? l.table.head.indexOf('Чтение') : -1;
  return (
    <div className="lesson-shell" style={{ maxWidth: 760 }}>
      <PageHead title={l.title} ar={l.titleAr} backTo="/grammar" />
      <div className="seg" style={{ marginBottom: 14 }}>
        <button className={mode === 'learn' ? 'on' : ''} onClick={() => setMode('learn')}>Изучение</button>
        <button className={mode === 'test' ? 'on' : ''} onClick={() => setMode('test')}>Проверка</button>
      </div>
      {mode === 'learn' ? (
        <>
          {l.sections.map((s) => <div key={s.title} className="card"><h3>{s.title}</h3><p style={{ margin: 0 }}><Rich>{s.text}</Rich></p></div>)}
          {l.table && (
            <div className="card scroll" style={{ overflowX: 'auto' }}>
              <table className="t">
                <thead><tr>{l.table.head.map((h) => <th key={h}>{h}</th>)}<th /></tr></thead>
                <tbody>
                  {l.table.rows.map((r, i) => (
                    <tr key={i}>
                      {r.map((cell, c) => (
                        <td key={c}>{arCols[c] ? <span className="ar ar-sm" lang="ar">{cell}</span> : c === trCol ? <span className="translit lat">{cell}</span> : <Rich>{cell}</Rich>}</td>
                      ))}
                      <td>{arCols[0] && <AudioButton text={r[0]} size="sm" />}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
          {l.mistakes && l.mistakes.length > 0 && (
            <div className="card"><h3>Типичные ошибки</h3><ul style={{ margin: 0, paddingLeft: 18 }}>{l.mistakes.map((m) => <li key={m} className="small"><Rich>{m}</Rich></li>)}</ul></div>
          )}
          <div className="row section">
            <button className="btn btn-primary" onClick={() => setMode('test')}>Проверить себя ({l.quiz.length})</button>
            {next && <Link to={'/grammar/' + next.id} className="btn">Дальше: {next.title}</Link>}
          </div>
        </>
      ) : (
        <QuizRunner make={() => grammarQuiz(l)} lessonId={l.id} onExit={() => setMode('learn')} title={l.title} />
      )}
    </div>
  );
}
export { Ar };
