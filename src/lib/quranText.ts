// Загрузка полного текста Корана (114 сур) из ./data/quran-text.json.
// 14 сур пути встроены в приложение (src/data/quran.json, с транслитерацией) и доступны сразу.
// Остальные загружаются один раз при первом открытии и кэшируются (в установленной версии — и офлайн).
import { useEffect, useState } from 'react';
import { quran } from './content';

export interface FullSura { b: string | null; ar: string[]; ru: string[] }
let cache: Record<string, FullSura> | null = null;
let pending: Promise<Record<string, FullSura>> | null = null;

export function loadAll(): Promise<Record<string, FullSura>> {
  if (cache) return Promise.resolve(cache);
  if (!pending) {
    pending = fetch('./data/quran-text.json')
      .then((r) => { if (!r.ok) throw new Error('HTTP ' + r.status); return r.json(); })
      .then((j) => { cache = j.suras; return cache!; })
      .catch((e) => { pending = null; throw e; });
  }
  return pending;
}

export interface SuraData { bismillah: string | null; ayat: string[]; ru: string[]; tr: string[] | null }

export function useSura(n: number): { status: 'ready' | 'loading' | 'error'; data: SuraData | null; retry: () => void } {
  const emb = quran.suras[String(n)];
  const [state, setState] = useState<{ status: 'ready' | 'loading' | 'error'; data: SuraData | null }>(() =>
    emb ? { status: 'ready', data: { bismillah: emb.bismillah, ayat: emb.ayat, ru: emb.ru, tr: emb.tr } }
      : cache?.[n] ? { status: 'ready', data: { bismillah: cache[n].b, ayat: cache[n].ar, ru: cache[n].ru, tr: null } }
      : { status: 'loading', data: null });
  const [tick, setTick] = useState(0);
  useEffect(() => {
    if (state.status === 'ready') return;
    let alive = true;
    loadAll().then((all) => {
      const s = all[n];
      if (alive) setState(s ? { status: 'ready', data: { bismillah: s.b, ayat: s.ar, ru: s.ru, tr: null } } : { status: 'error', data: null });
    }).catch(() => alive && setState({ status: 'error', data: null }));
    return () => { alive = false; };
  }, [n, tick]);
  return { ...state, retry: () => { setState({ status: 'loading', data: null }); setTick((t) => t + 1); } };
}

export const kulievUrl = (s: number, a?: number) => `https://quran.com/${s}${a ? '/' + a : ''}?translations=45`;
