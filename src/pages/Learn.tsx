import { Rich } from '../components/Rich';
import { useStore } from '../lib/store';
import { curriculum, tajweed, grammar } from '../lib/content';
import { Link } from '../lib/router';
import { PageHead } from '../components/Layout';
import { Icon } from '../components/Icon';
import { nextLesson } from './Home';
import { JourneyMap } from '../components/Journey';

export function Learn() {
  const progress = useStore((s) => s.lessons);
  const nl = nextLesson(progress);
  return (
    <div>
      <PageHead title="Обучение" ar="رِحْلَة التَّعَلُّم" sub="Шесть уровней: от первой буквы до чтения Корана. Всё открыто — рекомендуем идти по порядку." />
      <div className="section">
        <div className="section-title"><h2>Шесть уровней</h2></div>
        <JourneyMap />
      </div>
      <div className="section-title" style={{ marginTop: 28 }}><h2>Уроки чтения · уровни 1–2</h2></div>
      <div className="roadmap">
        {curriculum.units.map((u) => (
          <section key={u.id}>
            <div className="unit-head">
              <h2 style={{ margin: 0 }}>{u.title}</h2>
              <span className="ar" lang="ar">{u.titleAr}</span>
            </div>
            {u.lessons.map((l, idx) => {
              const p = progress[l.id];
              const status = p?.done ? 'done' : nl?.id === l.id ? 'current' : '';
              return (
                <div key={l.id}>
                  {idx > 0 && <div className="node-line" />}
                  <Link to={'/lesson/' + l.id} className={'node ' + status}>
                    <div className="node-icon" lang="ar">{p?.done ? <Icon name="check" /> : <span>{/^[\u064B-\u0652]$/.test(l.icon) ? '\u0640' + l.icon : l.icon}</span>}</div>
                    <div className="node-body">
                      <b><Rich>{l.title}</Rich>{status === 'current' && <span className="chip chip-gold node-next">Дальше</span>}</b>
                      <span><Rich>{l.subtitle}</Rich> · ~{l.minutes} мин{p?.done ? ` · лучший результат ${p.best}%` : ''}</span>
                    </div>
                    <Icon name="chevron" size={18} />
                  </Link>
                </div>
              );
            })}
          </section>
        ))}
        <div className="unit-head"><h2 style={{ margin: 0 }}>Другие направления</h2></div>
        <div className="grid grid-2">
          <Link to="/tajweed" className="card" style={{ textDecoration: 'none', color: 'inherit' }}><div className="row"><Icon name="tajweed" /><b>Таджвид</b><span className="ar muted" lang="ar">التَّجْوِيد</span></div><div className="small muted" style={{ marginTop: 6 }}>{tajweed.lessons.length} уроков · примеры из аятов</div></Link>
          <Link to="/quran" className="card" style={{ textDecoration: 'none', color: 'inherit' }}><div className="row"><Icon name="quran" /><b>Мой путь к Корану</b></div><div className="small muted" style={{ marginTop: 6 }}>7 этапов · все 114 сур с проверенным текстом и чтецами</div></Link>
          <Link to="/grammar" className="card" style={{ textDecoration: 'none', color: 'inherit' }}><div className="row"><Icon name="grammar" /><b>Грамматика</b><span className="ar muted" lang="ar">النَّحْو وَالصَّرْف</span></div><div className="small muted" style={{ marginTop: 6 }}>{grammar.lessons.length} уроков · нахв и сарф</div></Link>
          <Link to="/dictionary" className="card" style={{ textDecoration: 'none', color: 'inherit' }}><div className="row"><Icon name="dictionary" /><b>Словарь</b></div><div className="small muted" style={{ marginTop: 6 }}>слова по темам и повторение</div></Link>
        </div>
      </div>
    </div>
  );
}
