#!/bin/sh
# Backup do banco do DEPPI. Roda no container deppi-backup (postgres:15-alpine,
# sh do BusyBox), que repete este script uma vez por dia.
#
# Só o banco: os arquivos enviados pelo site ficam no volume "uploads".
# Como restaurar: docs/deploy/PRODUCAO_SEGURA.md
set -eu
umask 077 # o backup contém dados de usuários

DESTINO="${BACKUP_DIR:-/backups}"
DIAS="${BACKUP_RETENTION_DAYS:-30}"
export PGHOST="${PGHOST:-postgres}" PGUSER="${PGUSER:-deppi}" PGDATABASE="${PGDATABASE:-deppi}"
export PGCONNECT_TIMEOUT="${PGCONNECT_TIMEOUT:-15}"

final="$DESTINO/deppi-$(date -u +%Y%m%dT%H%M%SZ).dump"
parcial="$DESTINO/.backup-$$.tmp"
trap 'rm -f "$parcial"' EXIT
trap 'exit 1' HUP INT TERM

erro() { echo "$(date -u +%FT%TZ) ERRO: $*" >&2; exit 1; }

pg_dump -Fc --lock-wait-timeout=60s -f "$parcial" || erro "pg_dump falhou; nenhum backup antigo foi apagado"
# Lê o arquivo inteiro, e não só o índice, para detectar dump corrompido.
pg_restore -f /dev/null "$parcial" || erro "o dump gerado está ilegível"
pg_restore --list "$parcial" | grep 'TABLE DATA' >/dev/null || erro "o banco não tem tabelas; backup descartado"
mv "$parcial" "$final"

# Só chega aqui com um backup novo e válido.
find "$DESTINO" -maxdepth 1 -type f -name 'deppi-*.dump' -mtime "+$DIAS" -exec rm -f {} +
find "$DESTINO" -maxdepth 1 -type f -name '.backup-*.tmp' -mtime +1 -exec rm -f {} +
echo "$(date -u +%FT%TZ) OK: $final ($(du -h "$final" | cut -f1))"
