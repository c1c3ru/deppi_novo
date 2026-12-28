#!/usr/bin/env bash
# Corrige o registro do Vol. 1 dos Anais em revista_edicoes (issue #90):
# ano 2025 e título "I Mostra Científica do IFCE Campus Maracanaú".
#
#   bash scripts/corrigir-vol1-2025.sh                 só consulta, não grava nada
#   bash scripts/corrigir-vol1-2025.sh --aplicar ID    backup + correção da edição ID
#
# Roda no servidor de produção. O ID é sempre informado por quem executa,
# depois de conferir na consulta que a edição é mesmo a I Mostra.
set -Eeuo pipefail
umask 077 # o backup contém dados de usuários

CONTAINER="${DEPPI_DB_CONTAINER:-deppi-postgres}"
DB_USER="${DB_USER:-deppi}"
DB_NAME="${DB_NAME:-deppi}"
API_URL="${DEPPI_API_URL:-http://127.0.0.1:4000/api}"
DESTINO="${DEPPI_BACKUP_DIR:-$HOME/deppi-deploy-backups}"

sql() {
  docker exec -i "$CONTAINER" psql -X -q -v ON_ERROR_STOP=1 -U "$DB_USER" -d "$DB_NAME" "$@"
}

consultar() {
  sql <<'SQL'
\echo '== Edições cadastradas =='
SELECT e.id, e.volume, e.ano, e.title, e.status, e.published_at,
       (SELECT count(*) FROM revista_artigos a WHERE a.edicao_id = e.id) AS trabalhos
  FROM revista_edicoes e ORDER BY e.volume, e.ano, e.id;
\echo '== Primeiros trabalhos de cada edição do Vol. 1 =='
SELECT edicao_id, id, title FROM (
  SELECT a.*, row_number() OVER (PARTITION BY a.edicao_id ORDER BY a."order", a.id) AS n
    FROM revista_artigos a JOIN revista_edicoes e ON e.id = a.edicao_id
   WHERE e.volume = 1) t
 WHERE n <= 5 ORDER BY edicao_id, n;
SQL
}

corrigir() {
  sql -v id="$1" <<'SQL'
BEGIN;
SET LOCAL lock_timeout = '10s';
LOCK TABLE revista_edicoes, revista_artigos IN SHARE ROW EXCLUSIVE MODE;
SELECT set_config('deppi.edicao_id', :'id', true) \g /dev/null
DO $$
DECLARE
  alvo CONSTANT integer := current_setting('deppi.edicao_id')::integer;
  novo_titulo CONSTANT text := 'I Mostra Científica do IFCE Campus Maracanaú';
  atual revista_edicoes%ROWTYPE;
  edicoes_antes text; edicoes_depois text;
  artigos_antes text; artigos_depois text;
  n integer;
BEGIN
  SELECT * INTO atual FROM revista_edicoes WHERE id = alvo;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Edição % não existe', alvo;
  END IF;
  IF atual.volume <> 1 OR atual.ano NOT IN (2025, 2026) THEN
    RAISE EXCEPTION 'Edição % é Vol. % (%), e não o Vol. 1 esperado', alvo, atual.volume, atual.ano;
  END IF;
  SELECT count(*) INTO n FROM revista_edicoes WHERE volume = 1 AND id <> alvo;
  IF n > 0 THEN
    RAISE EXCEPTION 'Há % outra(s) edição(ões) com volume 1: resolva a duplicidade antes', n;
  END IF;
  IF atual.ano = 2025 AND atual.title = novo_titulo THEN
    RAISE NOTICE 'Edição % já está correta, nada a alterar', alvo;
    RETURN;
  END IF;

  -- Impressão digital de tudo o que não pode mudar: demais campos de todas as
  -- edições, título e ano das outras edições e todos os trabalhos.
  SELECT md5(string_agg((CASE WHEN e.id = alvo
           THEN to_jsonb(e) - 'ano' - 'title' - 'updated_at' ELSE to_jsonb(e) END)::text, '|' ORDER BY e.id))
    INTO edicoes_antes FROM revista_edicoes e;
  SELECT count(*) || ':' || coalesce(md5(string_agg(to_jsonb(a)::text, '|' ORDER BY a.id)), '-')
    INTO artigos_antes FROM revista_artigos a;

  UPDATE revista_edicoes SET ano = 2025, title = novo_titulo, updated_at = now() WHERE id = alvo;

  SELECT md5(string_agg((CASE WHEN e.id = alvo
           THEN to_jsonb(e) - 'ano' - 'title' - 'updated_at' ELSE to_jsonb(e) END)::text, '|' ORDER BY e.id))
    INTO edicoes_depois FROM revista_edicoes e;
  SELECT count(*) || ':' || coalesce(md5(string_agg(to_jsonb(a)::text, '|' ORDER BY a.id)), '-')
    INTO artigos_depois FROM revista_artigos a;
  IF edicoes_antes IS DISTINCT FROM edicoes_depois OR artigos_antes IS DISTINCT FROM artigos_depois THEN
    RAISE EXCEPTION 'Outros dados mudaram junto: correção desfeita';
  END IF;

  RAISE NOTICE 'Antes:  Vol. % (%) "%"', atual.volume, atual.ano, atual.title;
  RAISE NOTICE 'Depois: Vol. 1 (2025) "%"', novo_titulo;
  RAISE NOTICE 'Trabalhos (quantidade:md5) antes=% depois=%', artigos_antes, artigos_depois;
  RAISE NOTICE 'Demais campos das edições (md5) antes=% depois=%', edicoes_antes, edicoes_depois;
END $$;
COMMIT;
SQL
}

aplicar() {
  local id="$1" carimbo backup
  carimbo=$(date +%Y%m%d%H%M%S)
  backup="$DESTINO/pre-issue-90-$carimbo.dump"
  consultar
  echo "== Backup =="
  docker exec "$CONTAINER" pg_dump -U "$DB_USER" -d "$DB_NAME" -Fc > "$backup"
  test -s "$backup"
  docker exec -i "$CONTAINER" pg_restore --list < "$backup" >/dev/null
  echo "Backup íntegro: $backup"
  echo "== Correção =="
  corrigir "$id" 2>&1
  consultar
  echo "== API =="
  # Edição em rascunho responde 404 para visitante: isso não é erro da correção.
  curl --max-time 10 -fsS "$API_URL/revista/edicoes/$id" 2>/dev/null |
    python3 -c 'import json,sys; e=json.load(sys.stdin); print("API:", e["volume"], e["ano"], e["title"], e["status"], len(e["artigos"]), "trabalhos")' 2>/dev/null ||
    echo "API não confirmou (edição em rascunho ou site fora do ar); confira pelo navegador"
}

case "${1:-}" in
  "") consultar; echo "Nada foi alterado. Para corrigir: $0 --aplicar ID" ;;
  --aplicar)
    [[ $# -eq 2 && "$2" =~ ^[1-9][0-9]{0,8}$ ]] || { echo "Uso: $0 --aplicar ID" >&2; exit 2; }
    mkdir -p "$DESTINO"
    evidencia="$DESTINO/issue-90-evidencias-$(date +%Y%m%d%H%M%S).txt"
    aplicar "$2" | tee "$evidencia"
    echo "Evidências salvas em: $evidencia"
    ;;
  *) echo "Uso: $0 [--aplicar ID]" >&2; exit 2 ;;
esac
