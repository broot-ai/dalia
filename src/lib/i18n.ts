// Localization Engine. Интерфейс: русский и английский.
// Учебные объяснения пока только на русском (см. ROADMAP.md).
// Чтобы добавить язык: скопируйте блок `en`, переведите строки и добавьте код в Settings.lang.
import { useStore } from './store';

const ru = {
  home: 'Главная', learn: 'Обучение', practice: 'Практика', quran: 'Коран', profile: 'Профиль',
  alphabet: 'Алфавит', rules: 'Правила чтения', makharij: 'Махаридж', tajweed: 'Таджвид', grammar: 'Грамматика',
  dictionary: 'Словарь', progress: 'Мой прогресс', settings: 'Настройки', about: 'Источники и методология',
  continue: 'Продолжить обучение', start: 'Начать', next: 'Дальше', check: 'Проверить', finish: 'Завершить',
  correct: 'Верно!', wrong: 'Не совсем', soon: 'Скоро', back: 'Назад', listen: 'Слушать', slow: 'Медленно',
  hello: 'Ас-саляму алейкум', reviewToday: 'Повторить сегодня', wordOfDay: 'Слово дня', lessonOfDay: 'Урок дня',
};
const en: typeof ru = {
  home: 'Home', learn: 'Learn', practice: 'Practice', quran: 'Quran', profile: 'Profile',
  alphabet: 'Alphabet', rules: 'Reading rules', makharij: 'Makharij', tajweed: 'Tajweed', grammar: 'Grammar',
  dictionary: 'Dictionary', progress: 'My progress', settings: 'Settings', about: 'Sources & methodology',
  continue: 'Continue learning', start: 'Start', next: 'Next', check: 'Check', finish: 'Finish',
  correct: 'Correct!', wrong: 'Not quite', soon: 'Soon', back: 'Back', listen: 'Listen', slow: 'Slowly',
  hello: 'As-salamu alaykum', reviewToday: 'Review today', wordOfDay: 'Word of the day', lessonOfDay: 'Lesson of the day',
};
const dict = { ru, en };
export type TKey = keyof typeof ru;
export function useT() {
  const lang = useStore((s) => s.settings.lang);
  return (k: TKey) => dict[lang]?.[k] ?? ru[k];
}
