import type { ReactElement } from 'react';
import { makharij } from '../lib/content';

// Условная учебная схема речевого аппарата (вид сбоку, лицо смотрит влево).
// Не анатомический рисунок: показывает только взаимное расположение пяти областей.
const SHAPES: Record<string, ReactElement> = {
  nasal: <path d="M70 52 Q150 34 236 56 L236 84 Q150 70 70 84 Z" />,
  lips: <path d="M22 100 Q40 92 48 104 L48 112 Q34 108 22 114 Z M22 140 Q34 134 48 138 L48 146 Q40 156 22 150 Z" />,
  tongue: <path d="M52 140 Q90 104 160 108 Q210 112 226 150 L226 170 L52 170 Z" />,
  throat: <path d="M236 96 L276 96 L276 246 L236 246 Z" />,
  jawf: <path d="M50 92 Q150 82 232 92 L282 92 L282 250 L230 250 L230 176 L50 176 Z" fill="none" strokeDasharray="6 5" strokeWidth="2.5" />,
};
const COLORS: Record<string, string> = { nasal: '#7a9cc6', lips: '#c46d6d', tongue: '#c8a35a', throat: '#2a6f58', jawf: '#8a8e8a' };

export function MakharijMap({ active, onPick }: { active: string | null; onPick: (id: string) => void }) {
  return (
    <svg viewBox="0 0 300 270" width="100%" style={{ maxWidth: 420, display: 'block', margin: '0 auto' }} role="img" aria-label="Схема областей артикуляции">
      <path d="M60 40 Q20 60 20 100 L20 150 Q20 190 50 200 L70 204 Q60 230 80 262" fill="none" stroke="var(--border)" strokeWidth="3" />
      <path d="M60 40 Q150 10 250 40 Q290 60 290 120 L290 262" fill="none" stroke="var(--border)" strokeWidth="3" />
      {makharij.zones.map((z) => {
        const on = active === z.id;
        const isOutline = z.id === 'jawf';
        return (
          <g key={z.id} className={'mk-zone' + (on ? ' on' : '')} onClick={() => onPick(z.id)}
            style={{ opacity: on ? 1 : 0.55 }} fill={isOutline ? 'none' : COLORS[z.id]} stroke={isOutline ? COLORS[z.id] : 'none'}
            role="button" tabIndex={0} aria-label={z.nameRu} onKeyDown={(e) => e.key === 'Enter' && onPick(z.id)}>
            {SHAPES[z.id]}
          </g>
        );
      })}
      <text x="150" y="64" fontSize="11" textAnchor="middle" fill="var(--text-2)">нос</text>
      <text x="140" y="160" fontSize="11" textAnchor="middle" fill="var(--text-2)">язык</text>
      <text x="256" y="180" fontSize="11" textAnchor="middle" fill="#fff" transform="rotate(-90 256 180)">горло</text>
      <text x="14" y="128" fontSize="11" textAnchor="middle" fill="var(--text-2)" transform="rotate(-90 14 128)">губы</text>
    </svg>
  );
}
