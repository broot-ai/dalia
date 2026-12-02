// Минимальный роутер. Текущий путь хранится в памяти и, если среда позволяет, дублируется в hash (#/path).
// Так приложение работает и на обычном хостинге (ссылки и кнопка «Назад» браузера),
// и внутри песочницы просмотрщика, где hash может не синхронизироваться.
import { useSyncExternalStore, type ReactNode, type MouseEvent } from 'react';

const readHash = () => {
  try { return location.hash.replace(/^#/, '') || ''; } catch { return ''; }
};
let current = readHash().startsWith('/') ? readHash() : '/';
const stack: string[] = [];
const subs = new Set<() => void>();
const emit = () => subs.forEach((f) => f());

if (typeof window !== 'undefined') {
  try { history.scrollRestoration = 'manual'; } catch { /* */ }
  window.addEventListener('hashchange', () => {
    const h = readHash();
    if (h.startsWith('/') && h !== current) { current = h; try { window.scrollTo({ top: 0 }); } catch { /* */ } emit(); }
  });
}

export function usePath() {
  return useSyncExternalStore((cb) => { subs.add(cb); return () => subs.delete(cb); }, () => current, () => '/');
}
export function navigate(to: string) {
  if (current === to) return;
  stack.push(current);
  current = to;
  try { if (readHash() !== to) location.hash = to; } catch { /* песочница: работаем без hash */ }
  try { window.scrollTo({ top: 0 }); } catch {}
  emit();
}
export function back(fallback = '/') {
  navigate(stack.pop() || fallback);
}

/** Сопоставляет путь с шаблоном вида /lesson/:id. */
export function match(pattern: string, path: string): Record<string, string> | null {
  const p = pattern.split('/').filter(Boolean);
  const a = path.split('?')[0].split('/').filter(Boolean);
  if (p.length !== a.length) return null;
  const params: Record<string, string> = {};
  for (let i = 0; i < p.length; i++) {
    if (p[i].startsWith(':')) params[p[i].slice(1)] = decodeURIComponent(a[i]);
    else if (p[i] !== a[i]) return null;
  }
  return params;
}

export function Link({ to, children, className, ...rest }: { to: string; children: ReactNode; className?: string; [k: string]: any }) {
  const onClick = (e: MouseEvent) => {
    if (e.metaKey || e.ctrlKey || e.shiftKey) return;
    e.preventDefault();
    navigate(to);
  };
  return <a href={'#' + to} className={className} onClick={onClick} {...rest}>{children}</a>;
}
