import { MiniPlayer } from './QuranPlayer';
import { AudioError } from './Audio';
import type { ReactNode } from 'react';
import { Link, usePath } from '../lib/router';
import { Logo } from './Logo';
import { Icon } from './Icon';
import { useT, type TKey } from '../lib/i18n';
import { useStore, streak } from '../lib/store';

const SIDE: { to: string; icon: string; key: TKey; sep?: boolean }[] = [
  { to: '/', icon: 'home', key: 'home' },
  { to: '/learn', icon: 'learn', key: 'learn' },
  { to: '/alphabet', icon: 'alphabet', key: 'alphabet' },
  { to: '/rules', icon: 'rules', key: 'rules' },
  { to: '/makharij', icon: 'mouth', key: 'makharij' },
  { to: '/tajweed', icon: 'tajweed', key: 'tajweed' },
  { to: '/grammar', icon: 'grammar', key: 'grammar' },
  { to: '/dictionary', icon: 'dictionary', key: 'dictionary' },
  { to: '/practice', icon: 'practice', key: 'practice' },
  { to: '/quran', icon: 'quran', key: 'quran' },
  { to: '/progress', icon: 'progress', key: 'progress', sep: true },
  { to: '/settings', icon: 'settings', key: 'settings' },
  { to: '/about', icon: 'info', key: 'about' },
];
const BOTTOM: { to: string; icon: string; key: TKey; also: string[] }[] = [
  { to: '/', icon: 'home', key: 'home', also: [] },
  { to: '/learn', icon: 'learn', key: 'learn', also: ['/lesson', '/alphabet', '/letter', '/rules', '/makharij', '/tajweed', '/grammar'] },
  { to: '/practice', icon: 'practice', key: 'practice', also: ['/review', '/dictionary', '/word'] },
  { to: '/quran', icon: 'quran', key: 'quran', also: [] },
  { to: '/progress', icon: 'user', key: 'profile', also: ['/settings', '/about'] },
];

export function Layout({ children, bare }: { children: ReactNode; bare?: boolean }) {
  const path = usePath();
  const t = useT();
  const s = useStore((x) => x);
  const isActive = (to: string, also: string[] = []) => (to === '/' ? path === '/' : path.startsWith(to) || also.some((a) => path.startsWith(a)));
  return (
    <div className="app">
      <a href="#main" className="skip-link" onClick={(e) => { e.preventDefault(); document.getElementById('main')?.focus(); }}>К содержимому</a>
      <nav className="sidebar" aria-label="Разделы">
        <Logo />
        {SIDE.map((l) => (
          <div key={l.to}>
            {l.sep && <div className="side-sep" />}
            <Link to={l.to} className={'side-link' + (isActive(l.to) ? ' active' : '')} aria-current={isActive(l.to) ? 'page' : undefined}>
              <Icon name={l.icon} size={20} /> {t(l.key)}
            </Link>
          </div>
        ))}
        <div className="spacer" />
        <div className="small muted" style={{ padding: '12px' }}>
          <span className="row" style={{ gap: 6 }}><Icon name="flame" size={16} /> {streak(s)} дн. · {s.xp} XP</span>
        </div>
      </nav>
      <main className="main" id="main" tabIndex={-1}>
        <div className="container">
          {!bare && (
            <div className="topbar">
              <Logo compact />
              <span className="chip"><Icon name="flame" size={14} /> {streak(s)}</span>
            </div>
          )}
          {children}
        </div>
      </main>
      <MiniPlayer />
      <AudioError />
      <nav className="bottom-nav" aria-label="Навигация">
        {BOTTOM.map((l) => (
          <Link key={l.to} to={l.to} className={isActive(l.to, l.also) ? 'active' : ''} aria-current={isActive(l.to, l.also) ? 'page' : undefined}>
            <Icon name={l.icon} size={22} />
            {t(l.key)}
          </Link>
        ))}
      </nav>
    </div>
  );
}

export function PageHead({ title, ar, sub, backTo }: { title: string; ar?: string; sub?: string; backTo?: string }) {
  return (
    <header style={{ marginBottom: 20 }}>
      {backTo && <Link to={backTo} className="btn btn-ghost small" aria-label="Назад" style={{ marginLeft: -12, marginBottom: 4 }}><Icon name="left" size={18} /> Назад</Link>}
      <div className="row" style={{ alignItems: 'baseline' }}>
        <h1 style={{ margin: 0 }}>{title}</h1>
        {ar && <span className="ar ar-sm muted" lang="ar">{ar}</span>}
      </div>
      {sub && <p className="muted" style={{ marginTop: 6 }}>{sub}</p>}
    </header>
  );
}

export function Progress({ value, gold }: { value: number; gold?: boolean }) {
  return <div className={'progress' + (gold ? ' gold' : '')} role="progressbar" aria-valuenow={Math.round(value * 100)} aria-valuemin={0} aria-valuemax={100}><span style={{ width: `${Math.min(100, Math.max(0, value * 100))}%` }} /></div>;
}
