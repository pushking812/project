#!/usr/bin/env bash
# Запускает MCP-сервер в HTTP-режиме (server.py --http). Версия run_server.ps1 для Termux/Linux.
# Использование:  ./run_server.sh [all|main|office] [порт]
#   all    - один сервер со всеми инструментами (по умолчанию)
#   main   - без office, vba, browser; имя ask; порт 8000
#   office - только office, vba, browser; имя ask-extra; порт 8001
# Уже заданные снаружи переменные не меняются.
# Ключ ASK_API_KEY здесь не хранится: переменная среды или mcp/.env (нужен только для legacy-бэкенда).

PART="${1:-all}"
PORT="${2:-0}"

case "$PART" in
    all|main|office) ;;
    *) echo "Неизвестная часть: $PART (допустимо: all, main, office)" >&2; exit 2 ;;
esac

cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1

if [ "$PART" = main ]; then
    export MCP_NAME=ask
    export MCP_SKIP_GROUPS='office,vba,browser'
    unset MCP_GROUPS
elif [ "$PART" = office ]; then
    export MCP_NAME=ask-extra
    export MCP_GROUPS='office,vba,browser'
    unset MCP_SKIP_GROUPS
    [ "$PORT" -le 0 ] && PORT=8001
fi

export MCP_BACKEND="${MCP_BACKEND:-api}"
export ASK_LOCAL_URL="${ASK_LOCAL_URL:-http://127.0.0.1:8737}"
export ASK_BASE_URL="${ASK_BASE_URL:-https://ask.oryxml.com}"
export ASK_HOST="${ASK_HOST:-127.0.0.1}"
export ASK_PORT="${ASK_PORT:-8000}"
[ "$PORT" -gt 0 ] && export ASK_PORT="$PORT"

echo "Backend: $MCP_BACKEND"
if [ "$MCP_BACKEND" = api ]; then
    echo "API URL: $ASK_LOCAL_URL (ask-code-server must be running)"
else
    echo "Ask site: $ASK_BASE_URL"
fi
echo "Part:    $PART (name: ${MCP_NAME:-ask})"
echo "Server:  http://$ASK_HOST:$ASK_PORT/mcp"

if [ "$MCP_BACKEND" != api ] && [ -z "${ASK_API_KEY:-}" ] && [ ! -f .env ]; then
    echo 'WARNING: ASK_API_KEY is not set and .env not found: legacy tools will return a key error.' >&2
fi

PY=.venv/bin/python
if [ ! -x "$PY" ]; then
    echo '.venv not found. Create it: python -m venv .venv && .venv/bin/python -m pip install -r requirements.txt' >&2
    exit 1
fi

exec "$PY" server.py --http
