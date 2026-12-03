import { Rich } from '../components/Rich';
import { useStore, streak, today } from '../lib/store';
import { allLessons, unitOfLesson, words, letters, lessonById, activityLink } from '../lib/content';
import { currentLevel } from '../lib/journey';
import { JourneyMap } from '../components/Journey';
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
  const allDone = Object.values(s.lessons).filter((l) => l.done).length;
  const due = Object.values(s.srs).filter((it) => isDue(it)).length;
  const wordsLearned = Object.entries(s.srs).filter(([k, v]) => k.startsWith('W:') && v.reps >= 2).length;
  const todayXp = s.days[today()]?.xp || 0;
  const dayIdx = Math.floor(Date.now() / 86_400_000);
  const pool = words.filter((w) => w.pos !== 'phr');
  const wod = pool[dayIdx % pool.length];
  const lvl = currentLevel(s);
  // Незаконченный урок важнее «следующего»: продолжаем с того же шага.
  const pos = s.lessonPos && lessonById[s.lessonPos.id] && !s.lessons[s.lessonPos.id]?.done ? s.lessonPos : null;
  const target = pos ? lessonById[pos.id] : nl;

  return (
    <div>
      <section className="hero">
        <div className="ornament"><LogoMark size={220} withHalo={false} /></div>
        <div className="row" style={{ gap: 8 }}>
          <span className="chip chip-gold">Уровень {lvl.n} · {lvl.title}</span>
          {s.name && <span className="small muted">{t('hello')}, {s.name}</span>}
        </div>
        <h1 style={{ marginTop: 10 }}>{pos ? 'Продолжим урок' : doneCount === 0 ? 'Начнём с первой буквы' : nl ? 'Следующий шаг' : 'Программа чтения пройдена'}</h1>
        {target && (
          <p className="muted" style={{ maxWidth: 480 }}>
            {unitOfLesson[target.id].title} · <b style={{ color: 'var(--text)' }}><Rich>{target.title}</Rich></b>
            {pos ? ` · шаг ${pos.step + 1} из ${pos.total}` : ` · ~${target.minutes} мин`}
          </p>
        )}
        <div className="row" style={{ marginTop: 14 }}>
          {target ? <Link to={'/lesson/' + target.id} className="btn btn-primary">{pos ? 'Продолжить' : doneCount === 0 ? t('start') : t('continue')} <Icon name="chevron" size={18} /></Link>
            : <Link to={lvl.to} className="btn btn-primary">К уровню «{lvl.title}» <Icon name="chevron" size={18} /></Link>}
          <Link to="/learn" className="btn">Вся программа</Link>
        </div>
        <div style={{ marginTop: 18, maxWidth: 420 }}>
          <div className="row small muted" style={{ justifyContent: 'space-between', marginBottom: 6 }}><span>Программа чтения</span><span>{doneCount} из {allLessons.length} уроков</span></div>
          <Progress value={doneCount / allLessons.length} />
        </div>
      </section>

      <div className="grid grid-4 section">
        <div className="card stat"><b>{Math.min(todayXp, 9999)}<small>/{s.settings.dailyGoal}</small></b><span>цель дня, XP</span><Progress value={todayXp / s.settings.dailyGoal} gold /></div>
        <div className="card stat"><b className="row" style={{ gap: 6 }}><Icon name="flame" /> {streak(s)}</b><span>{plural(streak(s), 'день', 'дня', 'дней')} подряд</span></div>
        <div className="card stat"><b>{wordsLearned}</b><span>{plural(wordsLearned, 'слово', 'слова', 'слов')} освоено</span></div>
        <div className="card stat"><b>{allDone}</b><span>{plural(allDone, 'урок', 'урока', 'уроков')} пройдено</span></div>
      </div>

      <div className="grid grid-2 section">
        <Link to={due > 0 ? '/review/due' : '/practice'} className="card card-link">
          <div className="row"><Icon name="refresh" /><h3 style={{ margin: 0 }}>{t('reviewToday')}</h3><span className="spacer" />{due > 0 ? <span className="chip chip-gold">{due}</span> : <span className="chip chip-ok">готово</span>}</div>
          <p className="muted small" style={{ margin: '8px 0 0' }}>{due > 0 ? `Пора повторить: ${due}. Это займёт пару минут.` : 'Сейчас повторять нечего. Новые элементы появятся после уроков.'}</p>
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
        <div className="section-title"><h2>Путь обучения</h2><Link to="/learn" className="small">Все уроки</Link></div>
        <JourneyMap compact />
      </div>

      {s.history.length > 0 && (
        <div className="section">
          <div className="section-title"><h2>Недавние занятия</h2></div>
          <div className="card list-card">
            {s.history.slice(0, 5).map((h) => {
              const a = activityLink(h.lessonId);
              return (
                <Link key={h.at} to={a.to} className="list-row">
                  <Icon name="check" size={18} /><span className="list-row-title"><Rich>{a.title}</Rich></span>
                  <span className="small muted">{h.score}% · {new Date(h.at).toLocaleDateString('ru-RU')}</span>
                </Link>
              );
            })}
          </div>
        </div>
      )}
      <p className="small muted section" style={{ textAlign: 'center' }}>Dália бесплатна: без рекламы, подписок и обязательной регистрации</p>
    </div>
  );
}

export function plural(n: number, one: string, few: string, many: string) {
  const m10 = n % 10, m100 = n % 100;
  if (m10 === 1 && m100 !== 11) return one;
  if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
  return many;
}

