# Запуск серверов в Termux (Android)

Termux-версии скриптов `start_servers.ps1` и `stop_servers.ps1`. Каждый сервер запускается в своём окне (терминале) `tmux`, как раньше во вкладке Windows Terminal. Оригиналы `.ps1` остались без изменений и нужны только на Windows.

## Файлы

| Файл | Назначение |
|---|---|
| `start_servers.sh` | запускает серверы, каждый в своём окне `tmux` |
| `stop_servers.sh` | останавливает серверы и закрывает окна |
| `mcp/run_server.sh` | запуск MCP-сервера (замена `run_server.ps1`) |
| `mcp/run_bot.sh` | запуск Telegram-бота (замена `run_bot.ps1`) |

## Установка (один раз)

```
pkg install tmux nodejs python curl
pkg install termux-api      # необязательно: wake-lock, чтобы Android не усыплял Termux
```

Для `termux-api` нужно ещё установить приложение Termux:API.

Права на запуск (если потеряны после клонирования или копирования):

```
chmod +x start_servers.sh stop_servers.sh mcp/run_server.sh mcp/run_bot.sh
```

Зависимости Node.js (`npm install`) ставьте как обычно. Папку `mcp/.venv` скрипт создаёт сам, если её нет, и ставит пакеты из `mcp/requirements.txt`.

## Переменные окружения

| Переменная | Нужна для | Примечание |
|---|---|---|
| `ASK_KEY` | сервер ASK HTTP (`npm start`) | только из среды: `export ASK_KEY=...` |
| `PROXY_TOKEN` | OpenAI Proxy | из среды или из `mcp/.env` |
| `TELEGRAM_BOT_TOKEN` | Telegram-бот | из среды или из `mcp/.env`, см. `docs/telegram-bot.md` |
| `ASK_API_KEY` | только legacy-бэкенд MCP | из среды или `mcp/.env` |

Если `ASK_KEY` или `PROXY_TOKEN` не заданы, скрипт только предупреждает и всё равно запускает серверы.

### Как задать переменные

Есть два места, и они не взаимозаменяемы:

| Куда | Что туда писать | Почему |
|---|---|---|
| среда (`export`) | `ASK_KEY` (обязательно только так) | сервер `npm start` файл `.env` не читает |
| файл `mcp/.env` | `PROXY_TOKEN`, `TELEGRAM_BOT_TOKEN`, `TELEGRAM_ALLOWED_USER_IDS`, `ASK_API_KEY` и остальные настройки Python-серверов | их читают `server.py`, `openai_proxy.py` и `telegram_bot.py` |

Если одна и та же переменная есть и в среде, и в `mcp/.env`, побеждает среда. Пустые значения в `.env` игнорируются.

**1. `ASK_KEY` (среда).** Только на текущий сеанс Termux:

```
export ASK_KEY='ваш_ключ'
./start_servers.sh
```

Чтобы не вводить его каждый раз, добавьте ту же строку в `~/.bashrc`:

```
echo "export ASK_KEY='ваш_ключ'" >> ~/.bashrc
source ~/.bashrc
```

Задавайте переменную в том же окне Termux, из которого запускаете `./start_servers.sh`: окна `tmux` получают её оттуда. Если вы изменили значение, выполните `./stop_servers.sh` и запустите серверы заново.

**2. Файл `mcp/.env`.** Скопируйте образец и откройте для правки:

```
cp mcp/.env.example mcp/.env
nano mcp/.env          # nano: pkg install nano
```

Раскомментируйте (уберите `#` в начале) и заполните нужные строки. Формат `KEY=VALUE`: без пробелов вокруг `=`, кавычки не нужны. Минимум:

```
PROXY_TOKEN=придуманный_вами_пароль
```

`PROXY_TOKEN` вы придумываете сами: это пароль, который клиенты (Cline и др.) будут передавать прокси. Он должен отличаться от `ASK_API_KEY`.

Для Telegram-бота добавьте (подробности в `docs/telegram-bot.md`):

```
TELEGRAM_BOT_TOKEN=123456789:AA...
TELEGRAM_ALLOWED_USER_IDS=123456789
```

Файл `mcp/.env` указан в `.gitignore`, в git он не попадёт.

Или без редактора, одной командой (токен окажется в истории команд оболочки):

```
echo 'PROXY_TOKEN=придуманный_вами_пароль' >> mcp/.env
```

**3. Разовая переменная** для одного запуска, не сохраняя её:

```
PROXY_TOKEN=значение START_BOT=1 ./start_servers.sh
```

**Проверка.** Запустите `./start_servers.sh`: если `ASK_KEY` или `PROXY_TOKEN` не найдены, скрипт напишет жёлтое предупреждение. Сами значения скрипты не печатают. Проверить, что `ASK_KEY` задана, можно так:

```
[ -n "$ASK_KEY" ] && echo задана || echo нет
```

Остальные переменные (порты, адреса, режимы) необязательны, их список с описанием и значениями по умолчанию в `mcp/.env.example`. Переменные самого Node-сервера (`ASK_SITE`, `ASK_MODE`, `ASK_PORT` и др.) задаются через `export` так же, как `ASK_KEY`; список в конце `mcp/.env.example`.

## Запуск

```
./start_servers.sh
```

Скрипт запускает серверы по очереди и после каждого проверяет `/health`: `[OK]` или `[FAIL]`. Затем он подключается к `tmux`.

Окна в сессии `ask-servers`:

| Окно | Что запускает | Порт |
|---|---|---|
| `NPM Server` | `npm start` (ASK HTTP) | 8737 |
| `MCP Server` | `./run_server.sh main` | 8000 |
| `MCP ask-extra` | `./run_server.sh office` | 8001 |
| `OpenAI Proxy` | `openai_proxy.py` | 8789 |
| `Telegram Bot` | `./run_bot.sh` | нет |

Окно `Telegram Bot` открывается, только если задан `START_BOT=1` и есть `TELEGRAM_BOT_TOKEN`.

Параметры запуска (переменные перед командой):

```
NO_ATTACH=1 ./start_servers.sh                 # не подключаться к tmux после запуска
START_BOT=1 ./start_servers.sh                 # запустить и Telegram-бота
ASK_TMUX_SESSION=my-name ./start_servers.sh    # другое имя сессии tmux
```

Если сессия с таким именем уже есть, скрипт ничего не запускает и подсказывает, что делать: остановить её или подключиться.

## Работа с окнами tmux

Префикс у всех команд `Ctrl+B`: нажмите его, отпустите, затем нажмите вторую клавишу.

| Действие | Клавиши |
|---|---|
| перейти в окно по номеру (0–4) | `Ctrl+B`, затем цифра |
| следующее / предыдущее окно | `Ctrl+B`, затем `n` / `p` |
| список окон | `Ctrl+B`, затем `w` |
| отключиться, серверы продолжат работать | `Ctrl+B`, затем `d` |

Мышь включена: окно можно выбрать касанием в строке состояния внизу.

Вернуться в сессию:

```
tmux attach -t ask-servers
```

Если сервер упал, его окно не закрывается (`remain-on-exit`), так что ошибку можно прочитать. Чтобы перезапустить один сервер, остановите всё и запустите заново (см. ниже) или выполните команду сервера вручную в новом окне.

## Остановка

```
./stop_servers.sh
```

Скрипт:
1. закрывает сессию `tmux`, вместе с окнами останавливаются и серверы;
2. добивает оставшиеся процессы через `pkill -f` по командной строке (на Android нельзя надёжно найти процесс по порту);
3. отпускает wake-lock, если он был взят.

Если вы запускали с другим `ASK_TMUX_SESSION`, задайте то же имя и при остановке.

## Если что-то не работает

| Симптом | Что проверить |
|---|---|
| `Не найден tmux` (или `node`, `npm`, `curl`) | `pkg install tmux nodejs python curl` |
| `[FAIL]` у сервера | откройте его окно в `tmux` и прочитайте ошибку; для ASK HTTP проверьте `ASK_KEY`, для OpenAI Proxy `PROXY_TOKEN` |
| не удалось создать `.venv` | `pkg install python`, затем вручную: `cd mcp && python -m venv .venv && .venv/bin/python -m pip install -r requirements.txt` |
| `Failed to build 'pydantic-core'` при создании `.venv` | на PyPI нет колёс pydantic-core для Android, pip пытается собрать его из Rust. Скрипт сначала берёт готовые колёса из индекса Termux User Repository; если для вашей версии Python их нет, выполните `pkg install rust binutils build-essential` и запустите `./start_servers.sh` снова (сборка 10–20 минут, не закрывайте Termux). Другие пакеты с Rust (`cryptography`, `rpds-py`) ставятся так же. Не хватает памяти: `CARGO_BUILD_JOBS=1 ./start_servers.sh` |
| `Ignoring pywin32: markers ...` | не ошибка: `pywin32` нужен только в Windows (VBA), на Android pip его пропускает |
| `Сессия tmux ... уже запущена` | `./stop_servers.sh` или `tmux attach -t ask-servers` |
| серверы перестают отвечать при выключенном экране | поставьте `termux-api` и приложение Termux:API (wake-lock), отключите для Termux оптимизацию батареи в настройках Android |
| `Permission denied` при запуске | `chmod +x start_servers.sh stop_servers.sh mcp/run_server.sh mcp/run_bot.sh` |

## Ограничения

- Полный запуск всего набора серверов на Android не проверялся: скрипты проверены только на синтаксис (`bash -n`).
- Вместо полной проверки `init_app.ps1` в `.sh` стоит облегчённая: `.venv` и наличие `ASK_KEY` и `PROXY_TOKEN`.
- Инструменты `office`, `vba`, `browser` в сервере `MCP ask-extra` я на Android не проверял. Работа с `.xlsm` / `.docm` (VBA), судя по заметкам проекта, требует установленного Office, поэтому на Android она, скорее всего, недоступна.
- Отдельные сессии приложения Termux (вместо окон `tmux`) возможны через `RUN_COMMAND`, но для этого нужно включить `allow-external-apps`. Сейчас это не сделано.
