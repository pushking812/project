#!/usr/bin/env bash
# start_servers.sh: версия start_servers.ps1 для Termux.
# Вместо вкладок Windows Terminal каждый сервер запускается в своём окне (терминале) tmux
# в одной сессии. Окна: NPM Server, MCP Server, MCP ask-extra, OpenAI Proxy, Telegram Bot.
#
# Установка в Termux:  pkg install tmux nodejs python curl
# Использование:       ./start_servers.sh
#   NO_ATTACH=1        не подключаться к tmux после запуска
#   START_BOT=1        запустить и Telegram-бота (нужен TELEGRAM_BOT_TOKEN)
#   ASK_TMUX_SESSION   имя сессии tmux (по умолчанию ask-servers)
# Переключение окон в tmux: Ctrl+B, затем номер (0-4) или n / p; отключиться: Ctrl+B, затем d.
# Вернуться:           tmux attach -t ask-servers
# Остановить:          ./stop_servers.sh

set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MCP_DIR="$ROOT/mcp"
SESSION="${ASK_TMUX_SESSION:-ask-servers}"

cyan()  { printf '\033[36m%s\033[0m\n' "$*"; }
green() { printf '\033[32m%s\033[0m\n' "$*"; }
red()   { printf '\033[31m%s\033[0m\n' "$*"; }
yellow(){ printf '\033[33m%s\033[0m\n' "$*"; }
gray()  { printf '\033[90m%s\033[0m\n' "$*"; }

for cmd in tmux curl node npm; do
    if ! command -v "$cmd" >/dev/null 2>&1; then
        red "Не найден $cmd. В Termux: pkg install tmux nodejs python curl"
        exit 1
    fi
done
[ -d "$MCP_DIR" ] || { red "Не найдена папка: $MCP_DIR"; exit 1; }

if tmux has-session -t "$SESSION" 2>/dev/null; then
    yellow "Сессия tmux '$SESSION' уже запущена. Остановите её (./stop_servers.sh) или подключитесь: tmux attach -t $SESSION"
    exit 1
fi

# --- Проверка окружения (облегчённый аналог init_app.ps1) ---
cyan 'Проверка окружения...'
PY="$MCP_DIR/.venv/bin/python"
if [ ! -x "$PY" ] || ! "$PY" -c 'import mcp, pydantic_core' >/dev/null 2>&1; then
    yellow '.venv для mcp не найден или не готов, создаю заново...'
    command -v python >/dev/null 2>&1 || { red 'Не найден python. В Termux: pkg install python'; exit 1; }
    rm -rf "$MCP_DIR/.venv"
    # Для pydantic-core, cryptography, Pillow и др. нет колёс на PyPI для Android:
    # берём готовые из индекса Termux User Repository, иначе pip соберёт их из исходников (нужен Rust).
    export PIP_EXTRA_INDEX_URL="${PIP_EXTRA_INDEX_URL:-https://termux-user-repository.github.io/pypi/}"
    if ! python -m venv "$MCP_DIR/.venv" || ! "$PY" -m pip install -r "$MCP_DIR/requirements.txt"; then
        rm -rf "$MCP_DIR/.venv"   # иначе следующий запуск сочтёт сломанный .venv готовым
        red 'Не удалось подготовить .venv, серверы не запущены.'
        yellow 'Если ошибка про сборку pydantic-core / Rust: pkg install rust binutils build-essential, затем запустите скрипт снова (сборка идёт ~10-20 минут).'
        yellow 'Подробности: docs/termux.md, раздел «Если что-то не работает».'
        exit 1
    fi
fi
if [ -z "${ASK_KEY:-}" ]; then
    yellow 'ASK_KEY не задана: сервер ASK HTTP (npm start) её читает только из среды (export ASK_KEY=...).'
fi
if [ -z "${PROXY_TOKEN:-}" ] && ! grep -qs '^[[:space:]]*PROXY_TOKEN[[:space:]]*=' "$MCP_DIR/.env"; then
    yellow 'PROXY_TOKEN не задан (среда или mcp/.env): OpenAI Proxy может не запуститься.'
fi

# Не даём Android усыпить Termux, пока работают серверы (нужен пакет termux-api, если есть)
command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock

cyan 'Инициализация запуска серверов...'

test_server() {  # url any
    local code
    code=$(curl -s -o /dev/null -w '%{http_code}' --connect-timeout 2 "$1" 2>/dev/null)
    code=$((10#${code:-0}))
    if [ "$2" = 1 ]; then [ "$code" -gt 0 ]; else [ "$code" -eq 200 ]; fi
}

show_status() {  # name url any [timeout]
    local name="$1" url="$2" any="$3" timeout="${4:-30}" i=0 ok=0
    while :; do
        if test_server "$url" "$any"; then ok=1; break; fi
        i=$((i + 1)); [ "$i" -ge "$timeout" ] && break
        sleep 1
    done
    printf '%s ' "$name"
    if [ "$ok" = 1 ]; then green '[OK]'; else red '[FAIL] (смотрите окно сервера в tmux)'; fi
}

FIRST=1
open_tab() {  # title dir command
    local title="$1" dir="$2" command="$3"
    if [ "$FIRST" = 1 ]; then
        tmux new-session -d -s "$SESSION" -n "$title" -c "$dir" "$command"
        # окно с упавшим сервером остаётся, чтобы можно было прочитать ошибку
        tmux set-option -t "$SESSION" remain-on-exit on >/dev/null
        tmux set-option -t "$SESSION" mouse on >/dev/null
        FIRST=0
    else
        tmux new-window -t "$SESSION:" -n "$title" -c "$dir" "$command"
    fi
}

cyan 'Запуск серверов:'

open_tab 'NPM Server' "$ROOT" 'npm start'
show_status 'Сервер ASK HTTP' 'http://127.0.0.1:8737/health' 0

open_tab 'MCP Server' "$MCP_DIR" './run_server.sh main'
show_status 'Сервер MCP (ask)' 'http://127.0.0.1:8000/mcp' 1

open_tab 'MCP ask-extra' "$MCP_DIR" './run_server.sh office'
show_status 'Сервер MCP (ask-extra)' 'http://127.0.0.1:8001/mcp' 1

open_tab 'OpenAI Proxy' "$MCP_DIR" '.venv/bin/python openai_proxy.py'
show_status 'Сервер OpenAI Proxy' 'http://127.0.0.1:8789/healthz' 0

# Telegram-бот запускается, только если токен уже задан: иначе окно сразу упало бы с ошибкой.
BOT_IN_ENV=0; [ -n "${TELEGRAM_BOT_TOKEN:-}" ] && BOT_IN_ENV=1
BOT_IN_FILE=0; grep -qs '^[[:space:]]*TELEGRAM_BOT_TOKEN[[:space:]]*=' "$MCP_DIR/.env" && BOT_IN_FILE=1
printf 'Telegram Bot   '
if [ "${START_BOT:-}" != 1 ]; then
    # Временно выключен. Чтобы вернуть: START_BOT=1 ./start_servers.sh
    gray "[--] отключён (включить: START_BOT=1 ./start_servers.sh)"
elif [ "$BOT_IN_ENV" = 1 ] || [ "$BOT_IN_FILE" = 1 ]; then
    open_tab 'Telegram Bot' "$MCP_DIR" './run_bot.sh'
    green '[OK] окно запущено (лог в нём же)'
else
    gray '[--] TELEGRAM_BOT_TOKEN не задан: см. docs/telegram-bot.md'
fi

cyan 'Порты: ASK 8737, MCP ask 8000, MCP ask-extra 8001, OpenAI Proxy 8789'
green 'Все процессы запущены!'
echo "Окна tmux (сессия $SESSION):"
tmux list-windows -t "$SESSION" -F '  #{window_index}: #{window_name}'

if [ "${NO_ATTACH:-}" != 1 ] && [ -t 0 ] && [ -t 1 ]; then
    echo 'Подключаюсь к tmux (Ctrl+B, затем d: отключиться, серверы продолжат работать)...'
    sleep 2
    if [ -n "${TMUX:-}" ]; then
        tmux switch-client -t "$SESSION"
    else
        exec tmux attach -t "$SESSION"
    fi
else
    echo "Подключиться: tmux attach -t $SESSION"
fi
