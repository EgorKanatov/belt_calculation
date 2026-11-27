#!/bin/bash
set -e
cd "$(dirname "$0")"

# Пути Homebrew и python.org на macOS.
export PATH="/opt/homebrew/bin:/usr/local/bin:/Library/Frameworks/Python.framework/Versions/Current/bin:$PATH"
for program in python3 initdb pg_ctl psql; do
    if ! command -v "$program" >/dev/null; then
        echo "Команда $program не найдена. Нужны Python 3 и PostgreSQL." >&2
        exit 1
    fi
done

# Отдельный кластер для проекта. Подключение через локальный сокет.
umask 077
storage="$PWD/.postgres"
data="$storage/data"
mkdir -p "$storage"
if ! mkdir "$storage/run.lock" 2>/dev/null; then
    echo "Расчёт уже запущен или осталась папка .postgres/run.lock после аварийного завершения." >&2
    exit 1
fi

started_here=0
cleanup() {
    if [ "$started_here" = 1 ]; then
        pg_ctl -D "$data" -m fast stop >/dev/null || true
    fi
    rmdir "$storage/run.lock"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

if [ ! -f "$data/PG_VERSION" ]; then
    echo "Первый запуск. Создаю локальную базу PostgreSQL."
    initdb -D "$data" --encoding=UTF8 --locale=C --auth-local=peer --auth-host=scram-sha-256 >/dev/null
fi

unset PGHOSTADDR PGSERVICE PGOPTIONS
export PGHOST="$storage" PGPORT=5432 PGUSER="$(id -un)" PGDATABASE=postgres PGCLIENTENCODING=UTF8

if ! pg_ctl -D "$data" status >/dev/null; then
    started_here=1
    pg_ctl -D "$data" -l "$storage/server.log" \
        -o "-c listen_addresses='' -c unix_socket_directories='\"$PGHOST\"'" start >/dev/null
fi

psql -X -q -w -v ON_ERROR_STOP=1 -f schema.sql
python3 main.py
