# Сервер аккаунтов DALIA (Cloudflare Worker + D1)

Нужен только полной версии DALIA (на Vercel, Cloudflare Pages и т. п.), чтобы пользователи могли
создать аккаунт по email и паролю и не терять прогресс. Страница DALIA в Claude использует вход
через аккаунт Claude, и сервер ей не нужен.

Сервер работает бесплатно в рамках бесплатного тарифа Cloudflare (Workers + D1).

## Развёртывание (один раз)

```bash
cd server
npx wrangler login                       # вход в Cloudflare
npx wrangler d1 create dalia             # создаст базу и покажет database_id
# вставьте database_id в wrangler.toml, а в ALLOWED_ORIGINS — адрес своей DALIA
npx wrangler d1 execute dalia --remote --file=schema.sql
npx wrangler deploy                      # покажет адрес, например https://dalia-accounts.<имя>.workers.dev
```

Затем в проекте DALIA создайте файл `.env` (или переменную окружения в Vercel):

```
VITE_DALIA_API=https://dalia-accounts.<имя>.workers.dev
```

и пересоберите сайт (`npm run build`). В настройках DALIA появится «Создать аккаунт / Войти».

## Что внутри

| Метод | Путь | Что делает |
|---|---|---|
| POST | /auth/register | регистрация `{email, password}` → `{token, email}` |
| POST | /auth/login | вход → `{token, email}` |
| POST | /auth/logout | выход (токен отзывается) |
| GET | /progress | прогресс `{data, savedAt}` (`data: null`, если его ещё нет) |
| PUT | /progress | сохранить прогресс |
| DELETE | /account | удалить аккаунт и все данные |

**Безопасность:**
- пароли хранятся как хеш PBKDF2-SHA256 (100 000 итераций) со случайной солью;
- сессии — случайный токен на 180 дней, в базе хранится только его SHA-256;
- ограничение попыток: 10 попыток входа на email и 30 запросов на IP за 15 минут;
- CORS разрешён только для адресов из `ALLOWED_ORIGINS`;
- одинаковый ответ на «нет такого email» и «неверный пароль».

**Пока нет:** подтверждения email и восстановления пароля. Для них нужен сервис отправки писем
(например, Resend или Cloudflare Email). Это следующий шаг.

## Проверка

```bash
node --experimental-strip-types test/worker.test.mjs   # 19 проверок на настоящем коде с SQLite
node --experimental-strip-types test/dev-server.mjs    # локальный сервер на http://localhost:8787
```

Для локальной разработки: `VITE_DALIA_API=http://localhost:8787 npm run dev`.
