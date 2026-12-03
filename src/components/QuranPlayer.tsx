// Плеер чтецов (по мотивам Tarteel): панель в читалке + мини-плеер на всех экранах.
import { useEffect, useState } from 'react';
import { useStore, setSettings } from '../lib/store';
import {
  reciters, reciterById, useRecitation, playQuran, pauseRecitation, resumeRecitation, stopRecitation, stepAyah,
  setRecitationRepeat, setRecitationRate, setRecitationAutoNext, embeddedFrame, ayahCount, warmUp,
} from '../lib/recitation';
import { suraTitle } from '../lib/content';
import { navigate, usePath } from '../lib/router';
import { Icon } from './Icon';

export function ReciterSelect({ compact }: { compact?: boolean }) {
  const id = useStore((s) => s.settings.reciter);
  const byAyah = reciters.filter((r) => r.mode === 'ayah');
  const bySura = reciters.filter((r) => r.mode === 'surah');
  return (
    <select
      className={'reciter-select' + (compact ? ' compact' : '')}
      value={reciterById(id).id}
      aria-label="Чтец"
      onChange={(e) => { stopRecitation(); setSettings({ reciter: e.target.value }); }}
    >
      <optgroup label="По аятам — подсветка и повтор">
        {byAyah.map((r) => <option key={r.id} value={r.id}>{r.ru}</option>)}
      </optgroup>
      <optgroup label="Целыми сурами">
        {bySura.map((r) => <option key={r.id} value={r.id}>{r.ru}</option>)}
      </optgroup>
    </select>
  );
}

export const SITE = 'https://broot-ai.github.io/dalia/';

const RATES: [number, string][] = [[0.75, '0.75×'], [1, '1×'], [1.25, '1.25×'], [1.5, '1.5×']];

function Seg<T extends number>({ items, value, onPick, label }: { items: [T, string][]; value: T; onPick: (v: T) => void; label: string }) {
  return (
    <div className="seg" role="group" aria-label={label}>
      {items.map(([v, l]) => <button key={v} className={value === v ? 'on' : ''} aria-pressed={value === v} onClick={() => onPick(v)}>{l}</button>)}
    </div>
  );
}

/** Текст состояния: «Аят 3 из 7 · повтор 2/3 · круг 1/2». */
function statusText(rec: ReturnType<typeof useRecitation>, total: number, repeat: number, rangeRepeat: number) {
  if (rec.status === 'loading' && rec.rep === 0) return 'Загружаем запись…';
  if (rec.ayah === 0) return 'Басмала';
  if (rec.ayah === null) return 'Сура целиком';
  let t = `Аят ${rec.ayah} из ${total}`;
  if (repeat > 1) t += ` · повтор ${rec.rep + 1}/${repeat}`;
  if (rangeRepeat > 1) t += ` · круг ${rec.lap + 1}/${rangeRepeat}`;
  return t;
}

export function QuranPlayer({ sura, start, ayahTotal }: { sura: number; start: number; ayahTotal: number }) {
  const s = useStore((x) => x.settings);
  const rec = useRecitation();
  const r = reciterById(s.reciter);
  const byAyah = r.mode === 'ayah';
  const mine = rec.sura === sura && rec.reciter === r.id;
  const loading = mine && rec.status === 'loading';
  const active = mine && rec.status === 'playing';
  const paused = mine && rec.status === 'paused';
  const [open, setOpen] = useState(false);
  const [from, setFrom] = useState(start);
  const [to, setTo] = useState(ayahTotal);
  // Нажатие на аят в тексте задаёт начало диапазона.
  useEffect(() => { setFrom(start); setTo((t) => Math.max(t, start)); }, [start]);
  useEffect(() => { setFrom(start); setTo(ayahTotal); }, [sura]); // eslint-disable-line react-hooks/exhaustive-deps

  const go = (o: { from?: number; to?: number } = {}) => playQuran(r.id, sura, {
    from: byAyah ? o.from ?? from : 1, to: byAyah ? o.to ?? to : undefined,
    repeat: s.ayahRepeat, rangeRepeat: s.rangeRepeat, rate: s.quranRate, autoNext: s.autoNext,
  });
  const onMain = () => { if (loading) return; if (active) pauseRecitation(); else if (paused) resumeRecitation(); else go(); };
  const range = byAyah && (from > 1 || to < ayahTotal);
  const label = loading ? 'Загрузка…' : active ? 'Пауза' : paused ? 'Продолжить' : range ? `Слушать ${from}–${to}` : 'Слушать суру';
  // Подгружаем первую запись заранее — первое нажатие звучит сразу.
  useEffect(() => { if (!mine) warmUp(r.id, sura, byAyah ? from : 1); }, [r.id, sura, from]); // eslint-disable-line react-hooks/exhaustive-deps
  const options = Array.from({ length: ayahTotal }, (_, i) => i + 1);

  return (
    <div className="qplayer">
      <div className="qplayer-row">
        <button className={'btn ' + (active ? '' : 'btn-primary')} onClick={onMain} aria-label={label} aria-busy={loading}>
          {loading ? <span className="spinner" aria-hidden="true" /> : <Icon name={active ? 'pause' : 'play'} size={18} fill={!active} />} {label}
        </button>
        {mine && byAyah && rec.status !== 'idle' && rec.status !== 'error' && (
          <>
            <button className="btn btn-icon qp-desk" title="Предыдущий аят" aria-label="Предыдущий аят" onClick={() => stepAyah(-1)}><Icon name="left" size={18} /></button>
            <button className="btn btn-icon flip qp-desk" title="Следующий аят" aria-label="Следующий аят" onClick={() => stepAyah(1)}><Icon name="left" size={18} /></button>
          </>
        )}
        {mine && rec.status !== 'idle' && rec.status !== 'error' && (
          <button className="btn btn-icon qp-desk" title="Стоп" aria-label="Стоп" onClick={stopRecitation}><Icon name="stop" size={18} /></button>
        )}
        <button className={'btn btn-icon' + (open ? ' btn-on' : '')} title="Настройки воспроизведения" aria-label="Настройки воспроизведения" aria-expanded={open} onClick={() => setOpen(!open)}><Icon name="settings" size={18} /></button>
        {mine && rec.status !== 'idle' && rec.status !== 'error' && (
          <span className="small qplayer-status qp-desk" aria-live="polite">{statusText(rec, ayahTotal, s.ayahRepeat, s.rangeRepeat)}</span>
        )}
      </div>
      <ReciterSelect compact />

      {open && (
        <div className="qplayer-panel">
          {byAyah ? (
            <>
              <div className="qp-line">
                <span className="small muted">Аяты</span>
                <div className="row qp-range">
                  <select aria-label="С аята" value={from} onChange={(e) => { const v = Number(e.target.value); setFrom(v); if (to < v) setTo(v); }}>
                    {options.map((n) => <option key={n} value={n}>с {n}</option>)}
                  </select>
                  <select aria-label="По аят" value={to} onChange={(e) => { const v = Number(e.target.value); setTo(v); if (from > v) setFrom(v); }}>
                    {options.map((n) => <option key={n} value={n}>по {n}</option>)}
                  </select>
                  {range && <button className="btn small" onClick={() => { setFrom(1); setTo(ayahTotal); }}>Вся сура</button>}
                </div>
              </div>
              <div className="qp-line">
                <span className="small muted">Повтор каждого аята</span>
                <Seg label="Повтор аята" items={[[1, '1×'], [3, '3×'], [5, '5×'], [10, '10×']]} value={s.ayahRepeat}
                  onPick={(n) => { setSettings({ ayahRepeat: n }); setRecitationRepeat(n); }} />
              </div>
              <div className="qp-line">
                <span className="small muted">Повтор всего отрывка</span>
                <Seg label="Повтор отрывка" items={[[1, '1×'], [2, '2×'], [3, '3×'], [5, '5×']]} value={s.rangeRepeat}
                  onPick={(n) => setSettings({ rangeRepeat: n })} />
              </div>
            </>
          ) : (
            <p className="small muted" style={{ margin: 0 }}>У этого чтеца записи целыми сурами: без подсветки, выбора аятов и повтора аята.</p>
          )}
          <div className="qp-line">
            <span className="small muted">Скорость</span>
            <Seg label="Скорость" items={RATES} value={s.quranRate} onPick={(n) => { setSettings({ quranRate: n }); setRecitationRate(n); }} />
          </div>
          <div className="qp-line">
            <span className="small muted">После суры — следующая</span>
            <Seg label="Автопереход" items={[[0, 'Нет'], [1, 'Да']]} value={s.autoNext ? 1 : 0}
              onPick={(n) => { setSettings({ autoNext: !!n }); setRecitationAutoNext(!!n); }} />
          </div>
          <p className="small muted" style={{ margin: 0 }}>Совет для заучивания: выберите 2–3 аята, повтор аята 3×, повтор отрывка 3×. Нажатие на аят в тексте делает его началом отрывка.</p>
        </div>
      )}

      {mine && rec.status === 'error' && (
        <div className="notice qplayer-err">
          {rec.error}{' '}
          {embeddedFrame
            ? <a href={`${SITE}#/quran/${sura}`} target="_blank" rel="noreferrer">Открыть Dália с плеером ↗</a>
            : rec.failedUrl && <a href={rec.failedUrl} target="_blank" rel="noreferrer">Открыть запись ↗</a>}
        </div>
      )}
      {embeddedFrame && !(mine && rec.status === 'error') && (
        <p className="notice qplayer-note">Здесь превью: звук чтецов на этой странице запрещён. <a href={`${SITE}#/quran/${sura}`} target="_blank" rel="noreferrer">Открыть Dália с плеером ↗</a></p>
      )}
    </div>
  );
}

/** Мини-плеер внизу экрана: виден на всех страницах, пока звучит Коран. */
export function MiniPlayer() {
  const rec = useRecitation();
  const s = useStore((x) => x.settings);
  const path = usePath();
  if (rec.sura === null || !(rec.status === 'playing' || rec.status === 'loading' || rec.status === 'paused')) return null;
  const r = reciterById(rec.reciter);
  const active = rec.status === 'playing';
  const loading = rec.status === 'loading';
  const onReader = new RegExp('^/quran/' + rec.sura + '(\\?|$)').test(path);
  return (
    <div className={'qmini' + (onReader ? ' on-reader' : '')} role="region" aria-label="Мини-плеер">
      <button className="btn btn-icon btn-primary" onClick={() => { if (loading) return; if (active) pauseRecitation(); else resumeRecitation(); }} aria-label={loading ? 'Загрузка' : active ? 'Пауза' : 'Продолжить'} aria-busy={loading}>
        {loading ? <span className="spinner" aria-hidden="true" /> : <Icon name={active ? 'pause' : 'play'} size={18} fill={!active} />}
      </button>
      <button className="qmini-text" onClick={() => navigate(`/quran/${rec.sura}${rec.ayah ? '?a=' + rec.ayah : ''}`)} title="Открыть суру">
        <b>{suraTitle(rec.sura)} · {statusText(rec, ayahCount(rec.sura), s.ayahRepeat, s.rangeRepeat)}</b>
        <span className="small muted">{r.ru}</span>
      </button>
      {r.mode === 'ayah' && <button className="btn btn-icon flip" onClick={() => stepAyah(1)} aria-label="Следующий аят"><Icon name="left" size={18} /></button>}
      <button className="btn btn-icon" onClick={stopRecitation} aria-label="Стоп"><Icon name="stop" size={18} /></button>
    </div>
  );
}
