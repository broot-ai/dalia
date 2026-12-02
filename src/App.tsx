import { useEffect, type ReactElement } from 'react';
import { usePath, match, Link } from './lib/router';
import { useStore } from './lib/store';
import { configureAudio } from './lib/audio';
import { Layout } from './components/Layout';
import { AudioError } from './components/Audio';
import { Home } from './pages/Home';
import { Learn } from './pages/Learn';
import { LessonPage } from './pages/LessonPage';
import { Alphabet, LetterPage, Rules, Makharij } from './pages/Reference';
import { Practice, ReviewSession, Flashcards, Speak } from './pages/Practice';
import { Dictionary, WordPage } from './pages/Dictionary';
import { ProgressPage, SettingsPage, About, applyTheme } from './pages/Account';
import { TajweedIndex, TajweedLesson, GrammarIndex, GrammarLesson } from './pages/Courses';
import { QuranHome, SuraReader, PathStage } from './pages/Quran';

const ROUTES: [string, (p: Record<string, string>, q: string) => ReactElement, boolean?][] = [
  ['/', () => <Home />],
  ['/learn', () => <Learn />],
  ['/lesson/:id', (p) => <LessonPage id={p.id} />, true],
  ['/alphabet', () => <Alphabet />],
  ['/letter/:id', (p) => <LetterPage id={p.id} />],
  ['/rules', () => <Rules />],
  ['/makharij', () => <Makharij />],
  ['/practice', () => <Practice />],
  ['/practice/cards', () => <Flashcards />, true],
  ['/practice/speak', () => <Speak />],
  ['/review/:mode', (p) => <ReviewSession mode={p.mode as any} />, true],
  ['/dictionary', () => <Dictionary />],
  ['/word/:id', (p) => <WordPage id={p.id} />],
  ['/quran', () => <QuranHome />],
  ['/quran/path/:id', (p) => <PathStage key={p.id} id={p.id} />],
  ['/quran/:n', (p, q) => <SuraReader key={p.n + q} n={Number(p.n)} query={q} />],
  ['/tajweed', () => <TajweedIndex />],
  ['/tajweed/:id', (p) => <TajweedLesson key={p.id} id={p.id} />],
  ['/grammar', () => <GrammarIndex />],
  ['/grammar/:id', (p) => <GrammarLesson key={p.id} id={p.id} />],
  ['/progress', () => <ProgressPage />],
  ['/settings', () => <SettingsPage />],
  ['/about', () => <About />],
];

export function App() {
  const path = usePath();
  const settings = useStore((s) => s.settings);

  useEffect(() => {
    applyTheme(settings.theme);
    document.documentElement.style.setProperty('--ar-scale', String(settings.arScale));
    document.documentElement.lang = settings.lang;
    document.documentElement.classList.toggle('reduce-motion', settings.reduceMotion);
    configureAudio(settings.rate, settings.voiceURI);
  }, [settings]);

  useEffect(() => {
    const mq = matchMedia('(prefers-color-scheme: dark)');
    const on = () => settings.theme === 'system' && applyTheme('system');
    mq.addEventListener?.('change', on);
    return () => mq.removeEventListener?.('change', on);
  }, [settings.theme]);

  let page: ReactElement | null = null;
  let bare = false;
  for (const [pattern, render, isBare] of ROUTES) {
    const params = match(pattern, path);
    if (params) { page = render(params, path.split('?')[1] || ''); bare = !!isBare; break; }
  }
  return (
    <Layout bare={bare}>
      {page ?? <div className="empty">Страница не найдена. <Link to="/">На главную</Link></div>}
      <AudioError />
    </Layout>
  );
}
