#!/usr/bin/env bash
# stop_servers.sh: версия stop_servers.ps1 для Termux.
# Закрывает сессию tmux со всеми окнами серверов (это останавливает и сами серверы),
# затем добивает оставшиеся процессы по командной строке.
SESSION="${ASK_TMUX_SESSION:-ask-servers}"

green() { printf '\033[32m%s\033[0m\n' "$*"; }

# 1. Сессия tmux: окна закрываются вместе с запущенными в них серверами
if command -v tmux >/dev/null 2>&1 && tmux has-session -t "$SESSION" 2>/dev/null; then
    tmux kill-session -t "$SESSION"
fi

# 2. Запасной вариант: процессы по командной строке (npm start, node, Python-серверы, бот)
PATTERN='ask-code-server|openai_proxy\.py|telegram_bot\.py|server\.py --http|run_server\.sh|run_bot\.sh'
if command -v pkill >/dev/null 2>&1; then
    pkill -f "$PATTERN" 2>/dev/null
    sleep 1
    pkill -9 -f "$PATTERN" 2>/dev/null
fi

# 3. Отпускаем wake-lock, взятый start_servers.sh
command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock

green 'Серверы остановлены, окна tmux закрыты.'
exit 0
