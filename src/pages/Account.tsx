// Прогресс, настройки, источники и разделы «в подготовке».
import { useRef, useState } from 'react';
import { useStore, setSettings, setName, exportData, importData, resetAll, streak, today, type Settings } from '../lib/store';
import { allLessons, curriculum, sources, letters, words } from '../lib/content';
import { isLearned } from '../lib/srs';
import { useAudio, configureAudio, play } from '../lib/audio';
import { Link } from '../lib/router';
import { PageHead, Progress as Bar } from '../components/Layout';
import { Icon } from '../components/Icon';
import { learnedLetters } from './Home';
import { RankCard, Achievements } from '../components/Journey';
import licenses from '../data/licenses.json';
import { AccountPanel } from '../components/AccountPanel';
import { ReciterSelect } from '../components/QuranPlayer';
import { reciters, reciterById, recitersInfo, useRecitation, playQuran, stopRecitation } from '../lib/recitation';

function ReciterSettings() {
  const id = useStore((x) => x.settings.reciter);
  const r = reciterById(id);
  const rec = useRecitation();
  const sample = rec.sura === 112 && rec.reciter === r.id && rec.status !== 'idle' && rec.status !== 'error';
  return (
    <div className="card section">
      <h3>Чтец Корана</h3>
      <div className="setting">
        <span>Чтец <span className="small muted">({reciters.length} на выбор)</span></span>
        <div className="row">
          <ReciterSelect />
          <button className="btn btn-icon" aria-label={sample ? 'Остановить образец' : 'Прослушать образец'} title="Образец: сура 112"
            onClick={() => (sample ? stopRecitation() : playQuran(r.id, 112, { from: 1 }))}>
            <Icon name={sample ? 'stop' : 'play'} size={18} />
          </button>
        </div>
      </div>
      <p className="small muted" style={{ margin: 0 }}>
        <span lang="ar" dir="rtl">{r.ar}</span> · {r.style} · {r.mode === 'ayah' ? 'по аятам: подсветка и повтор аята' : 'только целые суры'}.
        {' '}Записи — <a href={recitersInfo.sourceUrl} target="_blank" rel="noreferrer">alquran.cloud</a>; они принадлежат чтецам и используются в учебных целях.
      </p>
      {rec.status === 'error' && rec.sura === 112 && (
        <p className="notice">{rec.error} {rec.failedUrl && <a href={rec.failedUrl} target="_blank" rel="noreferrer">Открыть запись ↗</a>}</p>
      )}
    </div>
  );
}

export function ProgressPage() {
  const s = useStore((x) => x);
  const done = allLessons.filter((l) => s.lessons[l.id]?.done);
  const ll = learnedLetters(s.lessons);
  const learnedWords = Object.entries(s.srs).filter(([k, it]) => (k.startsWith('W:') || k.startsWith('R:')) && isLearned(it)).length;
  const days = [...Array(14)].map((_, i) => { const d = new Date(); d.setDate(d.getDate() - 13 + i); return { d, v: s.days[today(d)]?.xp || 0 }; });
  const max = Math.max(10, ...days.map((x) => x.v));
  const totalMin = Math.round(Object.values(s.days).reduce((a, b) => a + (b.seconds || 0), 0) / 60);
  const avg = done.length ? Math.round(done.reduce((a, l) => a + (s.lessons[l.id].best || 0), 0) / done.length) : 0;
  return (
    <div>
      <PageHead title="Мой прогресс" ar="تَقَدُّمِي" />
      <div className="card name-row">
        <div className="field">
          <label className="small muted" htmlFor="nm">Как к вам обращаться (необязательно)</label>
          <input id="nm" type="text" value={s.name} placeholder="Имя" onChange={(e) => setName(e.target.value.slice(0, 40))} />
        </div>
        <Link to="/settings" className="btn"><Icon name="settings" size={18} /> Настройки и аккаунт</Link>
      </div>
      <div className="section"><RankCard /></div>
      <div className="grid grid-4 section">
        <div className="card stat"><b>{s.xp}</b><span>XP всего</span></div>
        <div className="card stat"><b>{streak(s)}</b><span>дней подряд</span></div>
        <div className="card stat"><b>{totalMin} мин</b><span>время обучения</span></div>
        <div className="card stat"><b>{done.length}/{allLessons.length}</b><span>уроков</span></div>
        <div className="card stat"><b>{ll.length}/28</b><span>букв</span></div>
        <div className="card stat"><b>{learnedWords}</b><span>слов выучено</span></div>
        <div className="card stat"><b>{avg}%</b><span>средняя точность</span></div>
        <div className="card stat"><b>{s.mistakes.length}</b><span>в «Моих ошибках»</span></div>
      </div>
      <Achievements />
      <div className="card section">
        <h3>Активность за 2 недели</h3>
        <div style={{ display: 'flex', alignItems: 'flex-end', gap: 6, height: 110 }} role="img" aria-label="XP по дням">
          {days.map((x, i) => (
            <div key={i} style={{ flex: 1, display: 'flex', flexDirection: 'column', alignItems: 'center', gap: 4 }}>
              <div title={`${x.v} XP`} style={{ width: '100%', height: `${(x.v / max) * 80}px`, minHeight: x.v ? 4 : 2, background: x.v ? 'var(--accent)' : 'var(--border)', borderRadius: 4 }} />
              <span className="small muted" style={{ fontSize: '0.65rem' }}>{x.d.getDate()}</span>
            </div>
          ))}
        </div>
      </div>
      <div className="card section">
        <h3>Модули</h3>
        {curriculum.units.map((u) => {
          const n = u.lessons.filter((l) => s.lessons[l.id]?.done).length;
          return (
            <div key={u.id} style={{ padding: '8px 0' }}>
              <div className="row small" style={{ justifyContent: 'space-between' }}><span>{u.title}</span><span className="muted">{n}/{u.lessons.length}</span></div>
              <Bar value={n / u.lessons.length} />
            </div>
          );
        })}
      </div>
      <div className="card section">
        <h3>Буквы</h3>
        <div className="letter-grid" style={{ gridTemplateColumns: 'repeat(auto-fill, minmax(46px,1fr))' }}>
          {letters.map((l) => <Link key={l.id} to={'/letter/' + l.id} className={'letter-tile' + (ll.includes(l) ? ' learned' : '')} style={{ opacity: ll.includes(l) ? 1 : 0.45 }}><span className="ar" lang="ar" style={{ fontSize: '1.5rem' }}>{l.char}</span></Link>)}
        </div>
      </div>
      <p className="small muted section">Чтобы прогресс не потерялся и открывался на других устройствах, войдите в аккаунт в <Link to="/settings">настройках</Link>.</p>
    </div>
  );
}

export function SettingsPage() {
  const st = useStore((x) => x.settings);
  const audio = useAudio();
  const file = useRef<HTMLInputElement>(null);
  const [msg, setMsg] = useState('');
  const [confirmReset, setConfirmReset] = useState(false);
  const [backup, setBackup] = useState<string | null>(null);
  const [paste, setPaste] = useState('');
  const set = (p: Partial<Settings>) => {
    setSettings(p);
    if (p.theme) applyTheme(p.theme);
    if (p.arScale) document.documentElement.style.setProperty('--ar-scale', String(p.arScale));
    if (p.rate !== undefined || p.voiceURI !== undefined) configureAudio(p.rate ?? st.rate, p.voiceURI !== undefined ? p.voiceURI : st.voiceURI);
  };
  const seg = <K extends keyof Settings>(k: K, items: [Settings[K], string][]) => (
    <div className="seg">{items.map(([v, l]) => <button key={String(v)} className={st[k] === v ? 'on' : ''} onClick={() => set({ [k]: v } as Partial<Settings>)}>{l}</button>)}</div>
  );
  const download = async () => {
    const data = exportData();
    setBackup(data);
    const filename = `dalia-backup-${today()}.json`;
    try {
      const dl = await (window as any).claude?.use?.('downloads');
      if (dl) { await dl.save({ filename, data: new Blob([data], { type: 'application/json' }) }); setMsg('Файл резервной копии сохранён.'); return; }
    } catch { /* пользователь отказался или недоступно — ниже обычное скачивание и копирование */ }
    try {
      const blob = new Blob([data], { type: 'application/json' });
      const a = document.createElement('a');
      a.href = URL.createObjectURL(blob);
      a.download = filename;
      a.click();
      setTimeout(() => URL.revokeObjectURL(a.href), 1000);
    } catch { /* скачивание запрещено — остаётся копирование */ }
  };
  const copy = async () => {
    try { await navigator.clipboard.writeText(backup || exportData()); setMsg('Резервная копия скопирована. Сохраните её в заметках или отправьте себе.'); }
    catch { setMsg('Не удалось скопировать автоматически — выделите текст в поле и скопируйте вручную.'); }
  };
  const restorePaste = () => {
    const r = importData(paste);
    setMsg(r.ok ? 'Прогресс восстановлен.' : r.error || 'Ошибка');
    if (r.ok) setPaste('');
  };
  const upload = async (f: File) => {
    const r = importData(await f.text());
    setMsg(r.ok ? 'Прогресс восстановлен.' : r.error || 'Ошибка');
    if (r.ok) { const s2 = JSON.parse(await f.text()); const th = (s2.data || s2).settings?.theme; if (th) applyTheme(th); }
  };
  return (
    <div>
      <PageHead title="Настройки" ar="الْإِعْدَادَات" />
      <AccountPanel />
      <div className="card section">
        <div className="setting"><span>Язык интерфейса</span>{seg('lang', [['ru', 'Русский'], ['en', 'English']])}</div>
        <div className="setting"><span>Тема</span>{seg('theme', [['light', 'Светлая'], ['sepia', 'Сепия'], ['dark', 'Тёмная'], ['system', 'Системная']])}</div>
        <div className="setting">
          <div><div>Подсказка к арабскому тексту</div><div className="small muted">Русская транскрипция — приблизительная</div></div>
          {seg('translit', [['ru', 'Русская'], ['lat', 'Латиница'], ['none', 'Только арабский']])}
        </div>
        <div className="setting">
          <span>Размер арабского текста</span>
          <div className="row"><span className="ar" lang="ar" style={{ fontSize: `${1.6 * st.arScale}rem` }}>بِسْمِ</span>
            <input type="range" min={0.8} max={1.6} step={0.1} value={st.arScale} onChange={(e) => set({ arScale: Number(e.target.value) })} aria-label="Размер арабского текста" /></div>
        </div>
        <div className="setting"><span>Цель дня</span>{seg('dailyGoal', [[10, '10 XP'], [30, '30 XP'], [50, '50 XP'], [100, '100 XP']])}</div>
      </div>
      <div className="card section">
        <h3>Озвучка</h3>
        {audio.voices.length ? (
          <>
            <div className="setting">
              <span>Голос</span>
              <select style={{ width: 'auto' }} value={st.voiceURI || ''} onChange={(e) => set({ voiceURI: e.target.value || null })} aria-label="Голос">
                {audio.voices.map((v) => <option key={v.voiceURI} value={v.voiceURI}>{v.name} ({v.lang})</option>)}
              </select>
            </div>
            <div className="setting">
              <span>Скорость учебной озвучки</span>
              <div className="row"><input type="range" min={0.5} max={1.2} step={0.05} value={st.rate} onChange={(e) => set({ rate: Number(e.target.value) })} aria-label="Скорость" /><span className="small">{st.rate.toFixed(2)}×</span>
                <button className="btn btn-icon" onClick={() => play('مَرْحَبًا')} aria-label="Проверить голос"><Icon name="play" size={18} /></button></div>
            </div>
          </>
        ) : <p className="small muted">На этом устройстве нет арабского голоса для синтеза речи. Озвучка недоступна, остальные функции работают.</p>}
      </div>
      <ReciterSettings />
      <div className="card section">
        <h3>Доступность</h3>
        <div className="setting"><span>Меньше анимаций</span>{seg('reduceMotion', [[false, 'Нет'], [true, 'Да']])}</div>
        <p className="small muted">Все действия доступны с клавиатуры: Tab — переход, Enter — выбор, в упражнениях 1–4 — вариант ответа.</p>
      </div>
      <div className="card section">
        <h3>Мои данные</h3>
        <p className="small muted">Без аккаунта всё хранится только в этом браузере. Резервная копия — файл, который можно перенести на другое устройство.</p>
        <div className="row">
          <button className="btn" onClick={download}><Icon name="download" size={18} /> Экспорт прогресса</button>
          <button className="btn" onClick={() => file.current?.click()}><Icon name="upload" size={18} /> Импорт</button>
          <input ref={file} type="file" accept="application/json" hidden onChange={(e) => e.target.files?.[0] && upload(e.target.files[0])} />
          {!confirmReset && <button className="btn btn-danger" onClick={() => setConfirmReset(true)}><Icon name="trash" size={18} /> Сбросить всё</button>}
        </div>
        {confirmReset && (
          <div className="notice" style={{ marginTop: 10 }}>
            <p style={{ margin: '0 0 8px' }}>Удалить весь прогресс, настройки и историю? Это действие нельзя отменить.</p>
            <div className="row">
              <button className="btn btn-danger" onClick={() => { resetAll(); applyTheme('system'); setConfirmReset(false); setMsg('Данные удалены.'); }}>Да, удалить</button>
              <button className="btn" onClick={() => setConfirmReset(false)}>Отмена</button>
            </div>
          </div>
        )}
        {backup && (
          <div className="stack" style={{ marginTop: 12 }}>
            <p className="small muted" style={{ margin: 0 }}>Если файл не скачался (например, во встроенном просмотрщике), скопируйте резервную копию:</p>
            <textarea readOnly value={backup} rows={4} aria-label="Резервная копия" onFocus={(e) => e.currentTarget.select()} />
            <button className="btn" onClick={copy}>Скопировать</button>
          </div>
        )}
        <details style={{ marginTop: 12 }}>
          <summary className="small">Восстановить из скопированного текста</summary>
          <div className="stack" style={{ marginTop: 8 }}>
            <textarea rows={4} value={paste} onChange={(e) => setPaste(e.target.value)} placeholder="Вставьте сюда резервную копию" aria-label="Текст резервной копии" />
            <button className="btn" disabled={!paste.trim()} onClick={restorePaste}>Восстановить</button>
          </div>
        </details>
        {msg && <p className="notice" style={{ marginTop: 10 }}>{msg}</p>}
      </div>
    </div>
  );
}

export function applyTheme(t: Settings['theme']) {
  const v = t === 'system' ? (matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light') : t;
  document.documentElement.dataset.theme = v;
}

export function About() {
  return (
    <div>
      <PageHead title="Источники и методология" ar="الْمَصَادِر وَالْمَنْهَج" />
      <div className="card">
        <h3>Методика</h3>
        <p>{curriculum.methodology}</p>
        <p className="small muted">Транслитерация: ā ī ū — долгие гласные; ḥ ṣ ḍ ṭ ẓ — «твёрдые» и гортанные согласные; ʿ — айн; ʾ — хамза; sh, kh, gh, th, dh — диграфы. Русская подсказка приблизительная и не передаёт арабские звуки полностью.</p>
      </div>
      <div className="card"><h3>Озвучка</h3><p>{sources.audio.current}</p><p>{sources.audio.missing}</p>
        <p><b>Коран.</b> Аяты звучат только голосами чтецов ({reciters.length}): записи сервиса alquran.cloud (cdn.islamic.network). {recitersInfo.terms} Синтез речи для Корана не используется.</p></div>
      <div className="card">
        <h3>Источники</h3>
        {sources.sources.map((x) => (
          <div key={x.id} style={{ padding: '8px 0', borderBottom: '1px solid var(--border)' }}>
            <b>{x.title}</b>
            <div className="small">{x.use}</div>
            <div className="small muted">{x.license} {x.url && <a href={x.url} target="_blank" rel="noreferrer">{x.url}</a>}</div>
          </div>
        ))}
      </div>
      <div className="card">
        <h3>Лицензии</h3>
        <table className="t"><tbody>{(licenses as any).items.map((x: any) => <tr key={x.what}><td>{x.what}</td><td className="small">{x.license}</td></tr>)}</tbody></table>
      </div>
      <div className="card">
        <h3>Статус проверки контента</h3>
        <p className="small">Каждый материал имеет статус: <b>черновик</b> → <b>проверено автоматически</b> → <b>требуется проверка специалистом</b> → <b>проверено специалистом</b>. Сейчас контент Dália проверен автоматически: в упражнениях только изученные буквы; текст Корана и перевод совпадают с источником по контрольным суммам; каждый пример таджвида и каждое слово «Понимай Коран» найдены в указанном аяте. Но <b>специалистом контент ещё не проверен</b>. Слов в словаре: {words.length}.</p>
        <p className="notice">Dália помогает изучать чтение и таджвид, но не заменяет проверку произношения квалифицированным преподавателем.</p>
      </div>
    </div>
  );
}

