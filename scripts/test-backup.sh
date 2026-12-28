#!/usr/bin/env bash
# Testa scripts/backup.sh na mesma imagem de produção, com PostgreSQL real em
# um container descartável (nome próprio, sem tocar nos containers deppi-*).
set -euo pipefail
cd "$(dirname "$0")/.."
c="teste-backup-$$"
falha() { echo "FALHOU: $*"; exit 1; }
trap 'docker rm -fv "$c" >/dev/null 2>&1 || true' EXIT

# Causa da parada em produção: o script estava no .gitignore e nunca foi versionado.
git ls-files --error-unmatch scripts/backup.sh >/dev/null || falha "scripts/backup.sh fora do git"
git check-ignore -q client_secret_teste.json || falha "client_secret_*.json não está ignorado"
echo "ok: script versionado e segredos do Google ignorados"

docker run -d --name "$c" -e POSTGRES_USER=deppi -e POSTGRES_PASSWORD=teste -e POSTGRES_DB=deppi \
  -v "$PWD/scripts:/scripts:ro" postgres:15-alpine >/dev/null
sh_() { docker exec "$c" sh -euc "$1"; }
sql() { docker exec "$c" psql -h 127.0.0.1 -XqAt -v ON_ERROR_STOP=1 -U deppi -d "$1" -c "$2"; }
# O hostname (e não o socket local) faz a senha ser exigida, como em produção.
backup() { docker exec -e PGHOST="$(docker exec "$c" hostname)" -e PGPASSWORD="${1:-teste}" "$c" sh /scripts/backup.sh; }
# TCP só responde depois que a inicialização da imagem termina.
for _ in $(seq 60); do
  docker exec "$c" pg_isready -qh 127.0.0.1 -U deppi && break
  sleep 1
done
sh_ 'mkdir /backups; touch -d "2020-01-01 00:00" /backups/deppi-antigo.dump /backups/manual.dump; touch /backups/deppi-recente.dump'
antes=$(sh_ 'ls -A /backups')

if backup >/dev/null 2>&1; then falha "banco vazio deveria ser recusado"; fi
[[ "$(sh_ 'ls -A /backups')" == "$antes" ]] || falha "banco vazio alterou a pasta de backups"
echo "ok: recusa banco vazio e preserva os backups"

sql deppi "CREATE TABLE t (id serial PRIMARY KEY, nome text); INSERT INTO t (nome) SELECT 'Maracanaú ' || g FROM generate_series(1, 500) g"
if backup senha-errada >/dev/null 2>&1; then falha "senha errada deveria falhar"; fi
[[ "$(sh_ 'ls -A /backups')" == "$antes" ]] || falha "falha no dump alterou a pasta de backups"
echo "ok: falha no dump preserva os backups"

backup
novo=$(sh_ 'ls /backups/deppi-2*Z.dump')
[[ "$(sh_ "stat -c %a $novo")" == 600 ]] || falha "backup legível por outros usuários"
[[ "$(sh_ 'ls -A /backups' | sort)" == "$(printf '%s\n' "${novo##*/}" deppi-recente.dump manual.dump | sort)" ]] ||
  falha "retenção: $(sh_ 'ls -A /backups')"
echo "ok: apaga só backup automático vencido"

sh_ "createdb -U deppi restaurado; pg_restore -U deppi -d restaurado --exit-on-error $novo"
resumo="SELECT count(*), md5(string_agg(id || nome, ',' ORDER BY id)) FROM t"
[[ "$(sql restaurado "$resumo")" == "$(sql deppi "$resumo")" ]] || falha "dados restaurados diferentes"
echo "ok: backup restaurado com os mesmos dados"
echo "Todos os testes passaram"
