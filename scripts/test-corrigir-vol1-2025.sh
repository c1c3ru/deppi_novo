#!/usr/bin/env bash
# Testa scripts/corrigir-vol1-2025.sh num PostgreSQL real, em banco descartável.
# Usa a conexão das variáveis PG* (PGHOST, PGUSER, PGPASSWORD...). O "docker
# exec" é trocado pelo cliente local; o resto do script roda como em produção.
set -euo pipefail
cd "$(dirname "$0")/.."
script=scripts/corrigir-vol1-2025.sh
export DB_NAME="deppi_vol1_teste_$$" DB_USER="${PGUSER:-postgres}"
DEPPI_BACKUP_DIR=$(mktemp -d); export DEPPI_BACKUP_DIR
export DEPPI_API_URL=http://127.0.0.1:9
docker() { shift; [[ "$1" != -i ]] || shift; shift; "$@"; }
export -f docker
q() { psql -X -qAt -v ON_ERROR_STOP=1 -d "$DB_NAME" "$@"; }
trap 'dropdb --if-exists "$DB_NAME"; rm -rf "$DEPPI_BACKUP_DIR"' EXIT
createdb "$DB_NAME"

# Mesmas colunas das migrations 007 e 013.
q <<'SQL'
CREATE TABLE revista_edicoes (id serial PRIMARY KEY, volume int NOT NULL, ano int NOT NULL,
  title varchar(500) NOT NULL, description text, cover_image varchar(1000), status varchar(20) DEFAULT 'draft',
  published_at timestamptz, created_by int, created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(), edital_url varchar(1000));
CREATE UNIQUE INDEX ON revista_edicoes(volume, ano);
CREATE TABLE revista_artigos (id serial PRIMARY KEY, edicao_id int NOT NULL REFERENCES revista_edicoes ON DELETE CASCADE,
  title varchar(500) NOT NULL, summary text, authors varchar(1000), content text NOT NULL, "order" int DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now());
SQL
semear() {
  q <<'SQL'
TRUNCATE revista_edicoes, revista_artigos;
INSERT INTO revista_edicoes (id, volume, ano, title, status, published_at) VALUES
  (7, 1, 2026, 'Anais - Volume 1', 'published', '2026-01-02'), (9, 2, 2026, 'Volume 2', 'draft', NULL);
INSERT INTO revista_artigos (edicao_id, title, content) VALUES (7, 'A', 'a'), (7, 'B', 'b'), (9, 'C', 'c');
SQL
}
estado() { q -c "SELECT * FROM revista_edicoes ORDER BY id" -c "SELECT * FROM revista_artigos ORDER BY id"; }
preservado() { q -c "SELECT id, volume, status, published_at, created_at FROM revista_edicoes WHERE id=7" \
  -c "SELECT * FROM revista_edicoes WHERE id<>7" -c "SELECT * FROM revista_artigos ORDER BY id"; }
recusa() { # recusa DESCRIÇÃO MENSAGEM ARGS...
  local nome="$1" msg="$2" antes saida; shift 2
  antes=$(estado)
  if saida=$(bash "$script" "$@" 2>&1); then echo "FALHOU: $nome deveria ser recusado"; exit 1; fi
  grep -q "$msg" <<<"$saida" || { echo "FALHOU: $nome: $saida"; exit 1; }
  [[ "$(estado)" == "$antes" ]] || { echo "FALHOU: $nome alterou o banco"; exit 1; }
  echo "ok: recusa $nome"
}

semear; antes=$(estado)
bash "$script" >/dev/null
[[ "$(estado)" == "$antes" ]]; echo "ok: consulta não altera nada"

antes=$(preservado)
bash "$script" --aplicar 7 >/dev/null
[[ "$(q -c 'SELECT ano, title FROM revista_edicoes WHERE id=7')" == "2025|I Mostra Científica do IFCE Campus Maracanaú" ]]
[[ "$(preservado)" == "$antes" ]]
grep -q 'Antes:  Vol. 1 (2026) "Anais - Volume 1"' "$DEPPI_BACKUP_DIR"/issue-90-evidencias-*.txt
pg_restore -f - "$DEPPI_BACKUP_DIR"/pre-issue-90-*.dump | grep 'Anais - Volume 1' >/dev/null
echo "ok: corrige ano e título, preserva o resto, guarda backup e evidências"

antes=$(estado)
saida=$(bash "$script" --aplicar 7 2>&1)
grep -q 'já está correta' <<<"$saida"
[[ "$(estado)" == "$antes" ]]; echo "ok: repetir não altera nada"

semear
recusa "edição de outro volume" "não o Vol. 1 esperado" --aplicar 9
recusa "ID inexistente" "não existe" --aplicar 99
recusa "ID que não é número" "Uso:" --aplicar "7; DROP TABLE x"
q -c "INSERT INTO revista_edicoes (id, volume, ano, title) VALUES (8, 1, 2025, 'Duplicada')"
recusa "volume 1 duplicado" "duplicidade" --aplicar 7

semear
q <<'SQL'
CREATE FUNCTION apaga() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN DELETE FROM revista_artigos WHERE title='B'; RETURN NEW; END $$;
CREATE TRIGGER t AFTER UPDATE ON revista_edicoes FOR EACH ROW EXECUTE FUNCTION apaga();
SQL
recusa "perda de trabalhos (desfaz tudo)" "correção desfeita" --aplicar 7
echo "Todos os testes passaram"
