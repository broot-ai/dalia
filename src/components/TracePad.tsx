import { useEffect, useRef, type PointerEvent as RPE } from 'react';
import { Icon } from './Icon';

/** Практика письма пальцем или мышью поверх контура буквы. Проверка — визуальная, самостоятельная. */
export function TracePad({ glyph }: { glyph: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  const drawing = useRef(false);

  const setup = () => {
    const c = ref.current;
    if (!c) return;
    const r = c.getBoundingClientRect();
    const dpr = window.devicePixelRatio || 1;
    c.width = r.width * dpr;
    c.height = r.height * dpr;
    const ctx = c.getContext('2d')!;
    ctx.scale(dpr, dpr);
    ctx.lineCap = 'round';
    ctx.lineJoin = 'round';
    ctx.lineWidth = 9;
    ctx.strokeStyle = getComputedStyle(document.documentElement).getPropertyValue('--accent').trim() || '#1E5B47';
  };
  useEffect(setup, [glyph]);

  const pos = (e: RPE) => {
    const r = ref.current!.getBoundingClientRect();
    return { x: e.clientX - r.left, y: e.clientY - r.top };
  };
  const down = (e: RPE) => {
    drawing.current = true;
    ref.current!.setPointerCapture(e.pointerId);
    const ctx = ref.current!.getContext('2d')!;
    const p = pos(e);
    ctx.beginPath();
    ctx.moveTo(p.x, p.y);
  };
  const move = (e: RPE) => {
    if (!drawing.current) return;
    const ctx = ref.current!.getContext('2d')!;
    const p = pos(e);
    ctx.lineTo(p.x, p.y);
    ctx.stroke();
  };
  const up = () => { drawing.current = false; };
  const clear = () => { const c = ref.current!; c.getContext('2d')!.clearRect(0, 0, c.width, c.height); };

  return (
    <div className="stack" style={{ alignItems: 'center' }}>
      <div className="trace-wrap">
        <div className="ghost" lang="ar" dir="rtl">{glyph}</div>
        <canvas ref={ref} onPointerDown={down} onPointerMove={move} onPointerUp={up} onPointerCancel={up} aria-label="Поле для письма" />
      </div>
      <div className="row">
        <button className="btn" onClick={clear}><Icon name="refresh" size={18} /> Стереть</button>
      </div>
      <p className="small muted" style={{ textAlign: 'center', maxWidth: 320 }}>Обведи букву по контуру. Пиши справа налево и сверху вниз; точки ставь в конце. Проверка — самостоятельная: сравни с образцом.</p>
    </div>
  );
}
