#!/usr/bin/env bash
# Запускает Telegram-бота (telegram_bot.py). Версия run_bot.ps1 для Termux/Linux.
# Использование:  ./run_bot.sh
# Настройки берутся из mcp/.env или из среды (см. docs/telegram-bot.md):
#   TELEGRAM_BOT_TOKEN, TELEGRAM_ALLOWED_USER_IDS, TELEGRAM_MCP_URL, TELEGRAM_DEFAULT_MODE ...
# MCP-сервер должен быть запущен: ./run_server.sh main
# Токен здесь не хранится: положите его в mcp/.env (файл в .gitignore) или export TELEGRAM_BOT_TOKEN.

cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1

PY=.venv/bin/python
if [ ! -x "$PY" ]; then
    echo '.venv not found. Create it: python -m venv .venv && .venv/bin/python -m pip install -r requirements.txt' >&2
    exit 1
fi

export TELEGRAM_MCP_URL="${TELEGRAM_MCP_URL:-http://127.0.0.1:8000/mcp}"

if [ -z "${TELEGRAM_BOT_TOKEN:-}" ]; then
    echo 'WARNING: TELEGRAM_BOT_TOKEN is not set in the environment: the bot will look in mcp/.env (docs/telegram-bot.md).' >&2
fi

exec "$PY" telegram_bot.py
