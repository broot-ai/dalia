import { Rich } from '../components/Rich';
import { useStore, streak, today } from '../lib/store';
import { allLessons, curriculum, unitOfLesson, words, letters, lessonById } from '../lib/content';
import { isDue } from '../lib/srs';
import { Link } from '../lib/router';
import { Icon } from '../components/Icon';
import { Progress } from '../components/Layout';
import { LogoMark } from '../components/Logo';
import { AudioButton } from '../components/Audio';
import { Ar } from '../components/Ar';
import { useT } from '../lib/i18n';

export function nextLesson(done: Record<string, { done: boolean }>) {
  return allLessons.find((l) => !done[l.id]?.done);
}
export function learnedLetters(done: Record<string, { done: boolean }>) {
  const set = new Set<string>();
  for (const l of allLessons) if (done[l.id]?.done) (l.letters || []).forEach((c) => set.add(c));
  return letters.filter((l) => set.has(l.char));
}

export function Home() {
  const s = useStore((x) => x);
  const t = useT();
  const nl = nextLesson(s.lessons);
  const doneCount = allLessons.filter((l) => s.lessons[l.id]?.done).length;
  const due = Object.values(s.srs).filter((it) => isDue(it)).length;
  const wordsSeen = Object.keys(s.srs).filter((k) => k.startsWith('W:') || k.startsWith('R:')).length;
  const todayXp = s.days[today()]?.xp || 0;
  const dayIdx = Math.floor(Date.now() / 86_400_000);
  const wod = words.filter((w) => w.pos !== 'phr')[dayIdx % words.filter((w) => w.pos !== 'phr').length];
  const ll = learnedLetters(s.lessons);

  return (
    <div>
      <section className="hero">
        <div className="ornament"><LogoMark size={220} withHalo={false} /></div>
        <p className="muted" style={{ margin: 0 }}>{s.name ? `${t('hello')}, ${s.name}` : t('hello')}</p>
        <h1 style={{ marginTop: 4 }}>{doneCount === 0 ? 'Начнём с первой буквы' : nl ? 'Продолжим путь' : 'Программа чтения пройдена'}</h1>
        {nl && <p className="muted" style={{ maxWidth: 460 }}>{unitOfLesson[nl.id].title} · <b style={{ color: 'var(--text)' }}><Rich>{nl.title}</Rich></b> · ~{nl.minutes} мин</p>}
        <div className="row" style={{ marginTop: 14 }}>
          {nl ? <Link to={'/lesson/' + nl.id} className="btn btn-primary">{doneCount === 0 ? t('start') : t('continue')} <Icon name="chevron" size={18} /></Link>
            : <Link to="/practice" className="btn btn-primary">К практике</Link>}
          <Link to="/learn" className="btn">Вся программа</Link>
        </div>
        <div style={{ marginTop: 18, maxWidth: 420 }}>
          <div className="row small muted" style={{ justifyContent: 'space-between', marginBottom: 6 }}><span>Общий прогресс</span><span>{doneCount} из {allLessons.length} уроков</span></div>
          <Progress value={doneCount / allLessons.length} />
        </div>
      </section>

      <div className="grid grid-4 section">
        <div className="card stat"><b>{todayXp}/{s.settings.dailyGoal}</b><span>цель дня, XP</span><Progress value={todayXp / s.settings.dailyGoal} gold /></div>
        <div className="card stat"><b className="row" style={{ gap: 6 }}><Icon name="flame" /> {streak(s)}</b><span>дней подряд</span></div>
        <div className="card stat"><b>{ll.length}/28</b><span>букв изучено</span></div>
        <div className="card stat"><b>{wordsSeen}</b><span>слов в практике</span></div>
      </div>

      <div className="grid grid-2 section">
        <Link to="/practice" className="card" style={{ textDecoration: 'none', color: 'inherit' }}>
          <div className="row"><Icon name="refresh" /><h3 style={{ margin: 0 }}>{t('reviewToday')}</h3><span className="spacer" />{due > 0 ? <span className="chip chip-gold">{due}</span> : <span className="chip chip-ok">готово</span>}</div>
          <p className="muted small" style={{ marginTop: 8 }}>{due > 0 ? `Пора повторить: ${due}. Это займёт пару минут.` : 'Сейчас повторять нечего. Новые элементы появятся после уроков.'}</p>
        </Link>
        <div className="card">
          <div className="row"><Icon name="star" /><h3 style={{ margin: 0 }}>{t('wordOfDay')}</h3><span className="spacer" /><AudioButton text={wod.ar} size="sm" /></div>
          <div className="row" style={{ justifyContent: 'space-between', marginTop: 6 }}>
            <Link to={'/word/' + wod.id} className="small">{wod.ru}</Link>
            <Ar ar={wod.ar} tr={wod.tr} size="md" />
          </div>
        </div>
      </div>

      <div className="section">
        <div className="section-title"><h2>Быстрый доступ</h2></div>
        <div className="grid quick-grid">
          <QuickLink to="/alphabet" icon="alphabet" title="Алфавит" sub="28 букв и формы" />
          <QuickLink to="/dictionary" icon="dictionary" title="Словарь" sub={`${words.length} слов`} />
          <QuickLink to="/practice/speak" icon="mic" title="Послушай и повтори" sub="запись голоса" />
          <QuickLink to="/quran" icon="quran" title="Коран" sub="мой путь и суры" />
          <QuickLink to="/tajweed" icon="tajweed" title="Таджвид" sub="правила чтения" />
          <QuickLink to="/grammar" icon="grammar" title="Грамматика" sub="нахв и сарф" />
        </div>
      </div>

      {s.history.length > 0 && (
        <div className="section">
          <div className="section-title"><h2>Недавние занятия</h2></div>
          <div className="card">
            {s.history.slice(0, 5).map((h) => (
              <div key={h.at} className="row" style={{ padding: '6px 0', borderBottom: '1px solid var(--border)' }}>
                <Icon name="check" size={18} /> <Link to={'/lesson/' + h.lessonId}>{lessonById[h.lessonId]?.title || h.lessonId}</Link>
                <span className="spacer" /><span className="small muted">{h.score}% · {new Date(h.at).toLocaleDateString('ru-RU')}</span>
              </div>
            ))}
          </div>
        </div>
      )}
      <p className="small muted section" style={{ textAlign: 'center' }}>{curriculum.units.length} модулей чтения · без регистрации, рекламы и подписок</p>
    </div>
  );
}

function QuickLink({ to, icon, title, sub }: { to: string; icon: string; title: string; sub: string }) {
  return (
    <Link to={to} className="card" style={{ textDecoration: 'none', color: 'inherit', padding: 14 }}>
      <Icon name={icon} />
      <div style={{ fontWeight: 600, marginTop: 6 }}>{title}</div>
      <div className="small muted">{sub}</div>
    </Link>
  );
}
