import { Rich } from './Rich';
import { useEffect, useState, useCallback } from 'react';
import type { Exercise } from '../engine/exercises';
import { AudioButton } from './Audio';
import { Icon } from './Icon';
import { play } from '../lib/audio';
import { Ar } from './Ar';

/** Показывает одно упражнение: выбор ответа или сборку слова. После проверки — объяснение и правильный ответ. */
export function ExercisePlayer({ ex, onAnswer, onNext }: { ex: Exercise; onAnswer: (correct: boolean) => void; onNext: () => void }) {
  const [sel, setSel] = useState<number | null>(null);
  const [seq, setSeq] = useState<number[]>([]);
  const [result, setResult] = useState<null | boolean>(null);

  useEffect(() => { setSel(null); setSeq([]); setResult(null); }, [ex]);
  useEffect(() => {
    if (ex.kind === 'choice' && ex.stem?.audioOnly && ex.stem.audio) {
      // Автозвук только если браузер ещё считает это продолжением нажатия; иначе — кнопка «Слушать».
      const ua = (navigator as Navigator & { userActivation?: { isActive: boolean } }).userActivation;
      if (ua && !ua.isActive) return;
      const t = setTimeout(() => play(ex.stem!.audio!), 250);
      return () => clearTimeout(t);
    }
  }, [ex]);

  const built = ex.kind === 'build' ? seq.map((i) => ex.tiles[i]).join('') : '';
  const canCheck = ex.kind === 'choice' ? sel !== null : seq.length > 0;

  const check = useCallback(() => {
    if (result !== null || !canCheck) return;
    const ok = ex.kind === 'choice' ? sel === ex.answer : built === ex.target;
    setResult(ok);
    onAnswer(ok);
  }, [result, canCheck, ex, sel, built, onAnswer]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.target as HTMLElement)?.tagName === 'INPUT') return;
      if (e.key === 'Enter') { e.preventDefault(); result === null ? check() : onNext(); }
      if (ex.kind === 'choice' && result === null && /^[1-9]$/.test(e.key)) {
        const i = Number(e.key) - 1;
        if (i < ex.options.length) setSel(i);
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [check, onNext, result, ex]);

  return (
    <div className="step">
      <div className="prompt"><Rich>{ex.prompt}</Rich></div>

      {ex.kind === 'choice' && (
        <>
          {ex.stem && (ex.stem.ar || ex.stem.text || ex.stem.audio) && (
            <div className="card big-glyph" style={{ marginBottom: 16 }}>
              {ex.stem.ar && <div className={"ar " + (ex.stem.ar.length > 40 ? "ar-md quran" : ex.stem.ar.length > 14 ? "ar-lg" : "ar-xl")} lang="ar" dir="rtl">{ex.stem.ar}</div>}
              {ex.stem.sub && <div className="translit">{ex.stem.sub}</div>}
              {ex.stem.text && <div style={{ fontSize: '1.2rem' }}>{ex.stem.text}</div>}
              {ex.stem.audio && <div className="row" style={{ justifyContent: 'center', marginTop: 6 }}><AudioButton text={ex.stem.audio} size="lg" /></div>}
            </div>
          )}
          <div className={'options' + (ex.options.some((o) => o.label.length > 22) ? ' cols-1' : '')} role="radiogroup">
            {ex.options.map((o, i) => {
              const cls = result === null ? (sel === i ? ' selected' : '') : i === ex.answer ? ' correct' : sel === i ? ' wrong' : '';
              return (
                <button key={i} type="button" role="radio" aria-checked={sel === i} className={'option' + cls} disabled={result !== null} onClick={() => setSel(i)}>
                  {o.ar ? <span className="ar" lang="ar" dir="rtl">{o.label}</span> : <span style={{ fontWeight: 600 }}><Rich>{o.label}</Rich></span>}
                  {o.sub && <span className="small muted">{o.sub}</span>}
                </button>
              );
            })}
          </div>
        </>
      )}

      {ex.kind === 'build' && (
        <>
          {ex.hint && <p className="muted" style={{ textAlign: 'center' }}>{ex.hint}</p>}
          <div className="answer-line">
            <span className="ar ar-lg" lang="ar" dir="rtl">{built || ' '}</span>
          </div>
          <div className="tiles">
            {ex.tiles.map((t, i) => (
              <button key={i} type="button" className={'tile' + (seq.includes(i) ? ' used' : '')} disabled={result !== null} onClick={() => setSeq((s) => [...s, i])} lang="ar">{t}</button>
            ))}
          </div>
          <div className="row" style={{ justifyContent: 'center', marginTop: 10 }}>
            <button className="btn btn-ghost small" disabled={!seq.length || result !== null} onClick={() => setSeq((s) => s.slice(0, -1))}><Icon name="left" size={16} /> Убрать</button>
            <button className="btn btn-ghost small" disabled={!seq.length || result !== null} onClick={() => setSeq([])}>Очистить</button>
          </div>
        </>
      )}

      {result === null ? (
        <div style={{ marginTop: 20 }}>
          <button className="btn btn-primary btn-block" disabled={!canCheck} onClick={check}>Проверить</button>
          <div className="kbd-hint">Клавиши 1–4 — выбор, Enter — проверить</div>
        </div>
      ) : (
        <div className={'feedback ' + (result ? 'ok' : 'bad')} role="status">
          <div className="row">
            <Icon name={result ? 'check' : 'x'} />
            <h3 style={{ margin: 0 }}>{result ? 'Верно!' : 'Не совсем'}</h3>
            <span className="spacer" />
            {ex.audio && <AudioButton text={ex.audio} size="sm" />}
          </div>
          {!result && ex.kind === 'choice' && sel !== null && (
            <p className="small" style={{ margin: '8px 0 0' }}>
              Ваш ответ: {ex.options[sel].ar ? <span className="ar ar-sm" lang="ar">{ex.options[sel].label}</span> : <b>{ex.options[sel].label}</b>}
            </p>
          )}
          {!result && ex.kind === 'choice' && (
            <p style={{ margin: '4px 0 4px' }}>
              Правильный ответ: {ex.options[ex.answer].ar ? <span className="ar ar-sm" lang="ar">{ex.options[ex.answer].label}</span> : <b>{ex.options[ex.answer].label}</b>}
            </p>
          )}
          {!result && ex.kind === 'build' && <p style={{ margin: '8px 0 4px' }}>Правильно: <Ar ar={ex.target} size="sm" /></p>}
          <p className="small" style={{ margin: '6px 0 12px' }}><Rich>{ex.explain}</Rich>{!result && ' Мы вернёмся к этому в повторении.'}</p>
          <button className="btn btn-primary btn-block" onClick={onNext} autoFocus>Дальше</button>
        </div>
      )}
    </div>
  );
}
