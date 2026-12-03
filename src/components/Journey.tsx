// Карта пути обучения (6 уровней), XP-ступень и достижения — общие компоненты для Главной, Обучения и Прогресса.
import { useStore, streak } from '../lib/store';
import { journey, currentLevel, xpRank, achievements } from '../lib/journey';
import { Link } from '../lib/router';
import { Icon } from './Icon';
import { Progress } from './Layout';

export function JourneyMap({ compact }: { compact?: boolean }) {
  const s = useStore((x) => x);
  const levels = journey(s);
  const cur = currentLevel(s);
  return (
    <ol className={'journey' + (compact ? ' compact' : '')} aria-label="Путь обучения">
      {levels.map((l) => {
        const pct = Math.round((l.done / l.total) * 100);
        const state = pct >= 100 ? 'done' : l.n === cur.n ? 'current' : '';
        return (
          <li key={l.id} className={'journey-step ' + state}>
            <Link to={l.to} className="journey-link" aria-label={`Уровень ${l.n}: ${l.title}, ${pct}%`}>
              <span className="journey-num" aria-hidden="true">{pct >= 100 ? <Icon name="check" size={18} /> : l.n}</span>
              <span className="journey-body">
                <span className="journey-title">{l.title}{state === 'current' && <span className="chip chip-gold journey-chip">сейчас</span>}</span>
                {!compact && <span className="small muted">{l.subtitle}</span>}
                <span className="journey-bar"><Progress value={l.done / l.total} gold={state === 'current'} /></span>
                <span className="small muted">{l.done} из {l.total} {l.unit}</span>
              </span>
              <Icon name="chevron" size={18} />
            </Link>
          </li>
        );
      })}
    </ol>
  );
}

export function RankCard() {
  const xp = useStore((x) => x.xp);
  const r = xpRank(xp);
  return (
    <div className="card rank-card">
      <div className="rank-badge" aria-hidden="true">{r.rank}</div>
      <div style={{ flex: 1, minWidth: 0 }}>
        <div className="row" style={{ justifyContent: 'space-between' }}><b>Ступень {r.rank}</b><span className="small muted">{xp} XP</span></div>
        <Progress value={r.progress} gold />
        <div className="small muted" style={{ marginTop: 4 }}>До ступени {r.rank + 1}: {r.to - xp} XP</div>
      </div>
    </div>
  );
}

export function Achievements() {
  const s = useStore((x) => x);
  const list = achievements(s, streak(s));
  const got = list.filter((a) => a.got).length;
  return (
    <div className="section">
      <div className="section-title"><h2>Достижения</h2><span className="chip">{got} из {list.length}</span></div>
      <div className="ach-grid">
        {list.map((a) => (
          <div key={a.id} className={'ach' + (a.got ? ' got' : '')} title={a.desc}>
            <span className="ach-icon" aria-hidden="true"><Icon name={a.icon} size={20} /></span>
            <b>{a.title}</b>
            <span className="small muted">{a.desc}</span>
            <span className="sr-only">{a.got ? 'получено' : 'ещё не получено'}</span>
          </div>
        ))}
      </div>
    </div>
  );
}
