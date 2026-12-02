// Отображение аята с учебной цветовой разметкой.
// Сам текст аята не меняется: разметка накладывается поверх, по найденным фрагментам.
import { useState, type ReactNode } from 'react';

export interface Mark { frag: string; color: string; title?: string }

export function AyahText({ text, marks = [], hideFrom }: { text: string; marks?: Mark[]; hideFrom?: number }) {
  const ranges: { start: number; end: number; m: Mark }[] = [];
  for (const m of marks) {
    const f = m.frag.normalize('NFC');
    const i = text.indexOf(f);
    if (i < 0) continue;
    const r = { start: i, end: i + f.length, m };
    if (!ranges.some((x) => r.start < x.end && x.start < r.end)) ranges.push(r);
  }
  ranges.sort((a, b) => a.start - b.start);
  const out: ReactNode[] = [];
  let pos = 0;
  ranges.forEach((r, k) => {
    if (r.start > pos) out.push(text.slice(pos, r.start));
    out.push(
      <span key={k} className="tj" title={r.m.title} style={{ color: r.m.color, background: r.m.color + '1f' }}>{text.slice(r.start, r.end)}</span>
    );
    pos = r.end;
  });
  if (pos < text.length) out.push(text.slice(pos));
  if (hideFrom !== undefined) return <HiddenWords text={text} from={hideFrom} />;
  return <>{out}</>;
}

/** Режим заучивания: слова начиная с from скрыты, нажатие открывает слово. */
function HiddenWords({ text, from }: { text: string; from: number }) {
  const words = text.split(' ');
  return (
    <>
      {words.map((w, i) => (
        <span key={i}>
          {i >= from ? <HiddenWord w={w} /> : w}
          {i < words.length - 1 ? ' ' : ''}
        </span>
      ))}
    </>
  );
}
function HiddenWord({ w }: { w: string }) {
  const [open, setOpen] = useState(false);
  return <span className={open ? '' : 'hidden-word'} onClick={() => setOpen(true)} role="button" aria-label="Показать слово">{w}</span>;
}
