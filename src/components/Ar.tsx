import { useState } from 'react';
import { useStore } from '../lib/store';
import { latToRu } from '../lib/arabic';

/** Арабский текст с подсказкой транслитерации согласно настройке (рус / лат / нет). Подсказку можно открыть нажатием. */
export function Ar({ ar, tr, size = 'md', className = '' }: { ar: string; tr?: string; size?: 'sm' | 'md' | 'lg' | 'xl'; className?: string }) {
  const mode = useStore((s) => s.settings.translit);
  const [peek, setPeek] = useState(false);
  const hint = tr ? (mode === 'lat' || (mode === 'none' && peek) ? tr : mode === 'ru' ? latToRu(tr) : '') : '';
  return (
    <span className={'ar-block ' + className} style={{ display: 'inline-flex', flexDirection: 'column', alignItems: 'center' }}>
      <span className={`ar ar-${size}`} lang="ar" dir="rtl">{ar}</span>
      {tr && mode !== 'none' && <span className={'translit' + (mode === 'lat' ? ' lat' : '')}>{hint}</span>}
      {tr && mode === 'none' && (
        <button type="button" className="btn btn-ghost small" style={{ minHeight: 28, padding: '2px 8px' }} onClick={() => setPeek((p) => !p)}>
          {peek ? <span className="translit lat">{tr}</span> : 'подсказка'}
        </button>
      )}
    </span>
  );
}
