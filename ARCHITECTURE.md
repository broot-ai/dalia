# Архитектура DALIA

## Стек

React 19 + TypeScript + Vite. Единственная зависимость во время работы — React.

Отступления от исходного ТЗ:

| В ТЗ | Сделано | Почему |
|---|---|---|
| Tailwind CSS | Свои CSS-переменные (`src/styles/global.css`) | Дизайн-система из ~40 токенов, выведенных из логотипа; без сборочной зависимости. Tailwind можно подключить позже — токены переносятся в `@theme`. |
| React Router | Свой hash-роутер (`src/lib/router.tsx`, ~50 строк) | Работает на любом статическом хостинге без правил переадресации. |
| Zustand | Своё хранилище на `useSyncExternalStore` (`src/lib/store.ts`) | Тот же принцип, без зависимости. |
| IndexedDB / Dexie | `localStorage` + экспорт/импорт JSON | Прогресс занимает десятки килобайт. IndexedDB понадобится, когда появятся офлайн-аудио и текст Корана. |
| Lucide Icons | Свой набор SVG-иконок (`src/components/Icon.tsx`) | Единый стиль и никаких зависимостей. |

## Модули

```
src/
  data/                 ← учебный контент (JSON), отделён от кода
    alphabet.json  vowels.json  reading-rules.json  makharij.json
    lessons.json   vocabulary.json  sources.json  licenses.json  audio-manifest.json
  lib/
    content.ts   Content Management Layer — типы, индексы, «что изучено к уроку N»
    store.ts     Progress Engine — профиль, XP, серия, история, экспорт/импорт
    srs.ts       Spaced Repetition Engine — SM-2
    audio.ts     Audio Engine — одна запись за раз, запись → синтез → честная ошибка
    arabic.ts    формы букв (ZWJ), графемы, транслитерация
    i18n.ts      Localization Engine (RU/EN)
    router.tsx   маршрутизация
  engine/
    exercises.ts Exercise Engine — реестр генераторов упражнений
  components/    Layout, Logo, Icon, Ar (текст + транслитерация), Rich (арабский внутри русского),
                 AudioButton, ExercisePlayer, TracePad, MakharijMap
  pages/         Home, Learn, LessonPage (Lesson Engine), Reference (алфавит, буква, правила, махаридж),
                 Practice (повторение, карточки, «Послушай и повтори»), Dictionary, Account (прогресс, настройки, источники)
scripts/
  validate-content.mjs          проверка контента перед сборкой
  make-icons.mjs                SVG-знак и PNG-иконки PWA
  content/build-vocabulary.py   vocabulary.tsv + verbs.tsv → vocabulary.json
```

## Как устроен урок

`LessonPage` превращает запись из `lessons.json` в шаги:

1. повторение — 2 вопроса из того, что пора повторить, и из ошибок;
2. карточки с объяснением;
3. знакомство с новыми буквами или огласовками;
4. «Читаем» — слова с озвучкой;
5. 8–12 упражнений;
6. итог и рекомендация следующего шага.

Ошибка возвращает задание в конец урока и записывает элемент в SM-2 с оценкой 1.

## Как добавить тип упражнения

1. Напишите генератор в `GENERATORS` (`src/engine/exercises.ts`), который возвращает `ChoiceEx` или `BuildEx`.
2. Добавьте его имя в `typesFor()` для нужного вида урока.
3. Если у упражнения есть `srsKey` с новым префиксом, научите `exerciseForKey()` его повторять. Тест «каждый srsKey из уроков можно повторить» проверит это сам.

## Ключи повторения

`L:` буква · `W:` слово словаря · `R:` слово урока · `S:` слог · `M:` огласовка · `A:` слово с артиклем · `SM:` солнечная/лунная буква · `MK:` махрадж · `Q:` вопрос вводного урока.
