import { Rich } from '../components/Rich';
// Справочные разделы: алфавит, буква, правила чтения, махаридж.
import { useState } from 'react';
import { letters, letterById, alphabet, vowels, readingRules, makharij, letterByChar } from '../lib/content';
import { useStore } from '../lib/store';
import { Link } from '../lib/router';
import { PageHead } from '../components/Layout';
import { AudioButton, AudioNote } from '../components/Audio';
import { Ar } from '../components/Ar';
import { TracePad } from '../components/TracePad';
import { MakharijMap } from '../components/MakharijMap';
import { LetterVideo, letterVideos, videoCount } from '../components/LetterVideo';
import { LetterIntro, HamzaIntro } from './LessonPage';
import { learnedLetters } from './Home';
import { isLearned } from '../lib/srs';

export function Alphabet() {
  const s = useStore((x) => x);
  const learned = new Set(learnedLetters(s.lessons).map((l) => l.char));
  return (
    <div>
      <PageHead title="Алфавит" ar="الْحُرُوف الْعَرَبِيَّة" sub="28 букв. Нажми на букву: формы, произношение, примеры и письмо. Золотая точка — буква пройдена в уроках." />
      <div className="letter-grid">
        {letters.map((l) => (
          <Link key={l.id} to={'/letter/' + l.id} className={'letter-tile' + (learned.has(l.char) ? ' learned' : '')}>
            <span className="ar" lang="ar">{l.char}</span>
            <small>{l.nameRu}</small>
          </Link>
        ))}
        <Link to="/letter/hamza" className="letter-tile"><span className="ar" lang="ar">ء</span><small>Хамза</small></Link>
      </div>
      <div className="section">
        <div className="section-title"><h2>Похожие буквы</h2></div>
        <div className="grid grid-2">
          {alphabet.similarGroups.map((g) => (
            <div key={g.id} className="card">
              <div className="ar ar-md" lang="ar">{g.letters.join('  ')}</div>
              <p className="small muted" style={{ margin: 0 }}><Rich>{g.hint}</Rich></p>
            </div>
          ))}
        </div>
      </div>
      <div className="section card">
        <h3>Шесть несоединяемых букв</h3>
        <p className="ar ar-md" lang="ar" style={{ margin: 0 }}>ا د ذ ر ز و</p>
        <p className="small">Они соединяются с предыдущей буквой, но не со следующей. Поэтому в слове دَرَسَ после د и ر идёт разрыв — это не пробел между словами.</p>
      </div>
    </div>
  );
}

export function LetterPage({ id }: { id: string }) {
  const srs = useStore((s) => s.srs);
  const [tab, setTab] = useState<'learn' | 'write'>('learn');
  if (id === 'hamza') return <div><PageHead title="Хамза" backTo="/alphabet" /><HamzaIntro /></div>;
  const l = letterById[id];
  if (!l) return <div className="empty">Буква не найдена.</div>;
  const idx = letters.indexOf(l);
  const prev = letters[idx - 1], next = letters[idx + 1];
  const item = srs['L:' + l.char];
  return (
    <div>
      <PageHead title={`${l.nameRu}`} ar={l.nameAr} backTo="/alphabet" />
      <div className="row" style={{ marginBottom: 14 }}>
        <div className="seg">
          <button className={tab === 'learn' ? 'on' : ''} onClick={() => setTab('learn')}>Изучение</button>
          <button className={tab === 'write' ? 'on' : ''} onClick={() => setTab('write')}>Письмо</button>
        </div>
        <span className="spacer" />
        {item && <span className={'chip ' + (isLearned(item) ? 'chip-ok' : '')}>{isLearned(item) ? 'Выучена' : 'В повторении'}</span>}
      </div>
      {tab === 'learn' ? <><LetterIntro l={l} /><LetterVideo id={l.id} name={l.nameRu} /></> : <div className="card"><TracePad glyph={l.char} /></div>}
      <div className="row" style={{ marginTop: 16, justifyContent: 'space-between' }}>
        {prev ? <Link to={'/letter/' + prev.id} className="btn">← {prev.char} {prev.nameRu}</Link> : <span />}
        {next ? <Link to={'/letter/' + next.id} className="btn">{next.nameRu} {next.char} →</Link> : <Link to="/letter/hamza" className="btn">Хамза ء →</Link>}
      </div>
      <AudioNote />
    </div>
  );
}

export function Rules() {
  return (
    <div>
      <PageHead title="Правила чтения" ar="قَوَاعِد الْقِرَاءَة" sub="Огласовки, долгота, артикль и особые написания — справочник ко всем урокам." />
      <h2>Огласовки</h2>
      <div className="grid grid-2">
        {vowels.marks.map((m) => (
          <div key={m.id} className="card">
            <div className="row">
              <b>{m.nameRu}</b><span className="ar ar-sm muted" lang="ar">{m.nameAr}</span><span className="spacer" />
              <span className="ar ar-md" lang="ar">{m.example}</span><AudioButton text={m.example} size="sm" />
            </div>
            <p className="small" style={{ margin: '6px 0 0' }}><Rich>{m.explain}</Rich></p>
          </div>
        ))}
      </div>
      <h2 className="section">Долгие гласные и дифтонги</h2>
      <div className="card">
        <table className="t">
          <tbody>
            {vowels.long.map((v) => <tr key={v.id}><td><span className="ar ar-md" lang="ar">{v.long}</span></td><td className="translit lat">{v.tr}</td><td className="small"><Rich>{v.rule}</Rich></td><td><AudioButton text={v.long} size="sm" /></td></tr>)}
            {vowels.diphthongs.map((v) => <tr key={v.id}><td><span className="ar ar-md" lang="ar">{v.ar}</span></td><td className="translit lat">{v.tr}</td><td className="small"><Rich>{v.rule}</Rich></td><td><AudioButton text={v.ar} size="sm" /></td></tr>)}
          </tbody>
        </table>
        <p className="small muted" style={{ marginTop: 8 }}>{vowels.maddNote}</p>
      </div>
      <h2 className="section">Правила письма</h2>
      <div className="stack">
        {readingRules.rules.map((r) => (
          <div key={r.id} className="card">
            <div className="row"><h3 style={{ margin: 0 }}>{r.title}</h3><span className="ar ar-sm muted" lang="ar">{r.ar}</span></div>
            <p className="small" style={{ margin: '6px 0 0' }}><Rich>{r.explain}</Rich></p>
          </div>
        ))}
      </div>
      <h2 className="section">Артикль: примеры</h2>
      <div className="grid grid-3">
        {readingRules.articleExamples.map((e) => (
          <div key={e.ar} className="card" style={{ textAlign: 'center' }}>
            <Ar ar={e.ar} tr={e.tr} size="md" />
            <div className="small muted">{e.ru}</div>
            <span className={'chip ' + (e.type === 'sun' ? 'chip-gold' : '')}>{e.type === 'sun' ? 'солнечная' : 'лунная'}</span>
          </div>
        ))}
      </div>
    </div>
  );
}

export function Makharij() {
  const [zone, setZone] = useState<string | null>('throat');
  const z = makharij.zones.find((x) => x.id === zone);
  return (
    <div>
      <PageHead title="Махаридж" ar="مَخَارِج الْحُرُوف" sub="Места образования звуков. Нажми на область схемы, затем на букву." />
      <div className="grid grid-2">
        <div className="card"><MakharijMap active={zone} onPick={setZone} /></div>
        <div className="card">
          {z && (
            <>
              <div className="row"><h2 style={{ margin: 0 }}>{z.nameRu}</h2><span className="ar ar-sm muted" lang="ar">{z.nameAr}</span></div>
              <p className="small"><Rich>{z.explain}</Rich></p>
              {(z.sub || [{ ru: '', letters: z.letters }]).map((g, i) => (
                <div key={i} style={{ marginBottom: 10 }}>
                  {g.ru && <div className="small muted">{g.ru}</div>}
                  <div className="row">
                    {g.letters.map((c) => letterByChar[c]
                      ? <Link key={c} to={'/letter/' + letterByChar[c].id} className="btn" style={{ minWidth: 52 }}><span className="ar" lang="ar" style={{ fontSize: '1.5rem', lineHeight: 1.4 }}>{c}</span></Link>
                      : <span key={c} className="btn" style={{ minWidth: 52 }}><span className="ar" lang="ar" style={{ fontSize: '1.5rem', lineHeight: 1.4 }}>{c}</span></span>)}
                  </div>
                </div>
              ))}
            </>
          )}
        </div>
      </div>
      <div className="section card">
        <div className="row"><h3 style={{ margin: 0 }}>Видео произношения</h3><span className="spacer" /><span className="chip">{videoCount()} из 28</span></div>
        <p className="small">У каждой буквы в карточке есть место для короткого видео: как ставить губы и язык. Видео добавляются по мере того, как их записывает и проверяет преподаватель с иджазой.</p>
        <div className="video-grid">
          {letters.map((l) => (
            <Link key={l.id} to={'/letter/' + l.id} className={'btn video-chip' + (letterVideos[l.id] ? ' has' : '')} title={l.nameRu + (letterVideos[l.id] ? ' — есть видео' : ' — видео скоро')}>
              <span className="ar" lang="ar">{l.char}</span>
            </Link>
          ))}
        </div>
      </div>
      <div className="section card">
        <h3>Особое внимание</h3>
        <p className="ar ar-md" lang="ar" style={{ margin: 0 }}>ث ح خ ذ ص ض ط ظ ع غ ق</p>
        <p className="small">Этих звуков нет в русском языке, и русскоязычные ученики чаще всего ошибаются именно в них. Открой каждую букву: в карточке есть описание артикуляции и типичная ошибка.</p>
        <p className="notice">{makharij.note} Синтез речи не годится как эталон артикуляции — постановку сложных звуков лучше проверить у преподавателя.</p>
      </div>
    </div>
  );
}
