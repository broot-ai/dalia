import { useMemo, useState, useEffect } from 'react';
import type { Exercise } from '../engine/exercises';
import { ExercisePlayer } from './ExercisePlayer';
import { Progress } from './Layout';
import { grade, addXp, completeLesson } from '../lib/store';

/** Последовательность упражнений с повтором ошибок и итогом. */
export function QuizRunner({ make, lessonId, onExit, title }: { make: () => Exercise[]; lessonId?: string; onExit: () => void; title?: string }) {
  const [seed, setSeed] = useState(0);
  const base = useMemo(make, [seed]);
  const [queue, setQueue] = useState<{ ex: Exercise; retry?: boolean }[]>([]);
  const [i, setI] = useState(0);
  const [right, setRight] = useState(0);
  useEffect(() => { setQueue(base.map((ex) => ({ ex }))); setI(0); setRight(0); }, [base]);
  if (!queue.length) return <div className="empty">Нет заданий.</div>;
  if (i >= queue.length) {
    const score = Math.round((right / base.length) * 100);
    return (
      <div className="card" style={{ textAlign: 'center' }}>
        <div style={{ fontSize: 44 }}>{score >= 80 ? '🌟' : '🌱'}</div>
        <h2>Проверка завершена</h2>
        <p className="muted">С первой попытки: {right} из {base.length} ({score}%)</p>
        {score < 70 && <p className="notice" style={{ textAlign: 'left' }}>Перечитайте объяснение и попробуйте ещё раз — ошибки уже добавлены в повторение.</p>}
        <div className="row" style={{ justifyContent: 'center' }}>
          <button className="btn" onClick={() => setSeed((x) => x + 1)}>Ещё раз</button>
          <button className="btn btn-primary" onClick={onExit}>Готово</button>
        </div>
      </div>
    );
  }
  const cur = queue[i];
  return (
    <div>
      <div className="lesson-top"><Progress value={i / queue.length} /><span className="small muted">{i + 1}/{queue.length}</span></div>
      {title && <div className="small muted" style={{ marginBottom: 8 }}>{title}</div>}
      {cur.retry && <div className="chip chip-gold" style={{ marginBottom: 10 }}>Повтор ошибки</div>}
      <ExercisePlayer
        key={i}
        ex={cur.ex}
        onAnswer={(ok) => {
          if (!cur.retry && ok) { setRight((r) => r + 1); addXp(2); }
          if (cur.ex.srsKey) grade(cur.ex.srsKey, ok ? 4 : 1, cur.ex.label, lessonId);
          if (!ok && !cur.retry) setQueue((q) => [...q, { ex: cur.ex, retry: true }]);
        }}
        onNext={() => {
          if (i + 1 >= queue.length && lessonId) { completeLesson(lessonId, Math.round((right / base.length) * 100)); addXp(10); }
          setI(i + 1);
        }}
      />
    </div>
  );
}
