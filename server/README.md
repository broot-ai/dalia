# Сервер аккаунтов Dália

Cloudflare Worker (`src/index.js`, обычный JavaScript) + база D1 `dalia-accounts`. Вход без паролей: Telegram и Google.

## Настройки Worker
| Имя | Тип | Значение |
|---|---|---|
| `DB` | привязка D1 | `dalia-accounts` |
| `ALLOWED_ORIGINS` | переменная | `https://broot-ai.github.io` |
| `TELEGRAM_BOT` | переменная | имя бота без @ |
| `TELEGRAM_BOT_TOKEN` | **секрет** | токен от @BotFather (вводит владелец, в код не попадает) |
| `GOOGLE_CLIENT_ID` | переменная | OAuth Client ID (Web) из Google Cloud, можно позже |

В @BotFather для бота: `/setdomain` → `broot-ai.github.io`.

## Тесты
`node test/worker.test.mjs` — подписи Telegram (виджет и Mini App), Google JWT (RS256, aud, exp, подделка), прогресс, выход, лимит попыток, CORS.

## Бесплатный тариф (оценка)
Сайт сохраняет прогресс не чаще раза в 20 секунд и при закрытии вкладки. D1 бесплатно: 100 000 записей в день — это несколько тысяч активных учеников в день.
