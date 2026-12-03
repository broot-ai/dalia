// Vocabulary Engine: поиск, фильтр по темам, карточка слова, избранное.
import { useMemo, useState, type ReactNode } from 'react';
import { words, wordById, vocab } from '../lib/content';
import { useStore, toggleFavorite } from '../lib/store';
import { stripHarakat } from '../lib/arabic';
import { isLearned } from '../lib/srs';
import { Link } from '../lib/router';
import { PageHead } from '../components/Layout';
import { AudioButton } from '../components/Audio';
import { Ar } from '../components/Ar';
import { Icon } from '../components/Icon';

const norm = (s: string) => stripHarakat(s).toLowerCase().replace(/[ʿʾ\-\s]/g, '').normalize('NFD').replace(/[̀-ͯ]/g, '');

export function Dictionary() {
  const [q, setQ] = useState('');
  const [cat, setCat] = useState('all');
  const [onlyFav, setOnlyFav] = useState(false);
  const fav = useStore((x) => x.favorites);
  const srs = useStore((x) => x.srs);
  const s = { fav, srs };
  const list = useMemo(() => {
    const nq = norm(q);
    return words.filter((w) =>
      (cat === 'all' || w.cat === cat) && (!onlyFav || s.fav.includes(w.id)) &&
      (!nq || norm(w.ar).includes(nq) || norm(w.tr).includes(nq) || w.ru.toLowerCase().includes(q.toLowerCase()) || w.en.toLowerCase().includes(q.toLowerCase())));
  }, [q, cat, onlyFav, s.fav]);
  const learned = words.filter((w) => s.srs['W:' + w.id] && isLearned(s.srs['W:' + w.id])).length;

  return (
    <div>
      <PageHead title="Словарь" ar="الْقَامُوس" sub={`Проверенных слов сейчас: ${words.length} (цель первого уровня — 300). Выучено: ${learned}.`} />
      <div className="stack">
        <input type="search" placeholder="Поиск слова" value={q} onChange={(e) => setQ(e.target.value)} aria-label="Поиск по словарю" />
        <div className="row">
          <select value={cat} onChange={(e) => setCat(e.target.value)} style={{ width: 'auto', flex: 1 }} aria-label="Тема">
            <option value="all">Все темы</option>
            {Object.entries(vocab.categories).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
          </select>
          <button className={'btn' + (onlyFav ? ' btn-primary' : '')} onClick={() => setOnlyFav((x) => !x)}><Icon name="star" size={18} fill={onlyFav} /> Избранное</button>
        </div>
      </div>
      {onlyFav && s.fav.length > 0 && (
        <div className="notice row" style={{ marginTop: 10 }}>
          <span>Мой словарь: {s.fav.length}.</span><span className="spacer" />
          <Link to="/review/favorites" className="btn small btn-primary">Учить карточками</Link>
        </div>
      )}
      <p className="small muted" style={{ marginTop: 10 }}>{vocab.note}</p>
      <div className="card" style={{ padding: 6, marginTop: 8 }}>
        {list.length === 0 && <div className="empty">Ничего не найдено.</div>}
        {list.map((w) => (
          <Link key={w.id} to={'/word/' + w.id} className="row" style={{ padding: '10px 10px', borderBottom: '1px solid var(--border)', textDecoration: 'none', color: 'inherit' }}>
            <div style={{ flex: 1, minWidth: 0 }}>
              <div style={{ fontWeight: 600 }}>{w.ru}</div>
              <div className="small muted">{vocab.pos[w.pos]} · {vocab.categories[w.cat]}</div>
            </div>
            {s.fav.includes(w.id) && <Icon name="star" size={16} fill />}
            <Ar ar={w.ar} tr={w.tr} size="sm" />
          </Link>
        ))}
      </div>
    </div>
  );
}

export function WordPage({ id }: { id: string }) {
  const w = wordById[id];
  const fav = useStore((s) => s.favorites.includes(id));
  if (!w) return <div className="empty">Слово не найдено.</div>;
  const rows: [string, ReactNode][] = [
    ['Без огласовок', <span className="ar ar-sm" lang="ar">{w.plain}</span>],
    ['Транслитерация', <span className="translit lat">{w.tr}</span>],
    ['Перевод', w.ru], ['English', w.en], ['Часть речи', vocab.pos[w.pos]],
  ];
  if (w.gender) rows.push(['Род', w.gender === 'f' ? 'женский' : 'мужской']);
  if (w.plural) rows.push(['Множественное число', <span className="ar ar-sm" lang="ar">{w.plural}</span>]);
  if (w.root) rows.push(['Корень', <span className="ar ar-sm" lang="ar">{w.root}</span>]);
  rows.push(['Тема', vocab.categories[w.cat]], ['Уровень', vocab.levels.find((l) => l.id === w.level)?.name || String(w.level)], ['Статус проверки', w.status === 'auto-checked' ? 'проверено автоматически, ждёт проверки специалистом' : w.status]);
  return (
    <div>
      <PageHead title={w.ru} backTo="/dictionary" />
      <div className="card big-glyph">
        <Ar ar={w.ar} tr={w.tr} size="xl" />
        <div className="row" style={{ justifyContent: 'center', marginTop: 8 }}>
          <AudioButton text={w.ar} size="lg" />
          <button className={'btn' + (fav ? ' btn-primary' : '')} onClick={() => toggleFavorite(id)}><Icon name="star" size={18} fill={fav} /> {fav ? 'В избранном' : 'В избранное'}</button>
        </div>
      </div>
      <div className="card"><table className="t"><tbody>{rows.map(([k, v]) => <tr key={k}><th style={{ width: '40%' }}>{k}</th><td>{v}</td></tr>)}</tbody></table></div>
      {w.verb && (
        <div className="card">
          <h3>Формы глагола</h3>
          <table className="t">
            <tbody>
              <tr><th>Прошедшее (он)</th><td><Ar ar={w.ar} tr={w.tr} size="sm" /></td><td><AudioButton text={w.ar} size="sm" /></td></tr>
              <tr><th>Настоящее-будущее (он)</th><td><Ar ar={w.verb.present} tr={w.verb.presentTr} size="sm" /></td><td><AudioButton text={w.verb.present} size="sm" /></td></tr>
              <tr><th>Масдар (отглаг. имя)</th><td><Ar ar={w.verb.masdar} tr={w.verb.masdarTr} size="sm" /></td><td><AudioButton text={w.verb.masdar} size="sm" /></td></tr>
              <tr><th>Повелительное (ты, м.)</th><td><Ar ar={w.verb.imperative} tr={w.verb.imperativeTr} size="sm" /></td><td><AudioButton text={w.verb.imperative} size="sm" /></td></tr>
            </tbody>
          </table>
          <p className="small muted" style={{ marginTop: 8 }}>Полное спряжение появится вместе с курсом грамматики (сарф).</p>
        </div>
      )}
    </div>
  );
}
