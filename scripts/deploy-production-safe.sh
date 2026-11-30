#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
# Existing installation only. Never initialize a new database or delete volumes.
root=/home/deppi/deppi_novo
cd "$root"
test -s .env
docker compose version >/dev/null
exec 9>"$root/.production-deploy.lock"
flock -n 9 || { echo "Deploy already running"; exit 1; }
[[ "${DEPLOY_IMAGE:-}" =~ ^ghcr\.io/[a-z0-9._/-]+@sha256:[a-f0-9]{64}$ ]] || { echo "Expected immutable GHCR image"; exit 1; }
app=$(docker compose ps -q app)
db=$(docker compose ps -q postgres)
[[ -n "$app" && -n "$db" ]] || { echo "Existing running app and database required"; exit 1; }
# Fail closed unless uploads and PostgreSQL actually use named volumes.
for spec in "$app:/app/uploads" "$db:/var/lib/postgresql/data"; do
  id=${spec%%:*}; dest=${spec#*:}
  docker inspect --format '{{range .Mounts}}{{println .Type .Destination}}{{end}}' "$id" | grep -Fx "volume $dest" >/dev/null || { echo "Persistent mount missing: $dest"; exit 1; }
done
old=$(docker inspect --format '{{.Image}}' "$app")
rollback="deppi-local-rollback:$(date +%Y%m%d%H%M%S)"
docker image tag "$old" "$rollback"
# Use the installed Compose project and env, not a new project or generated credentials.
# The override is outside the checkout and only changes the application image.
override=$(mktemp)
trap 'rm -f "$override"' EXIT
printf 'services:\n  app:\n    image: "%s"\n' "$DEPLOY_IMAGE" > "$override"
compose=(docker compose -f "$root/docker-compose.yml" -f "$override")
"${compose[@]}" config --quiet
docker pull "$DEPLOY_IMAGE"
url=${PRODUCTION_URL:-http://localhost:4000}
url=${url%/}
healthy() {
  for ((i=0;i<24;i++)); do
    if curl --max-time 5 -fsS "$url/api/health" >/dev/null && curl --max-time 5 -fsS "$url/anais/expediente" >/dev/null; then return 0; fi
    sleep 5
  done
  return 1
}
# Save a database backup outside the repository before touching the app.
# Restore is manual: rolling back an image cannot undo incompatible migrations.
backup_dir="$HOME/deppi-deploy-backups"
mkdir -p "$backup_dir"
backup="$backup_dir/pre-deploy-$(date +%Y%m%d%H%M%S).dump"
docker exec "$db" pg_dump -U deppi -d deppi -Fc > "$backup"
test -s "$backup"
docker exec -i "$db" pg_restore --list < "$backup" >/dev/null
if "${compose[@]}" up -d --no-deps --no-build --pull never app && healthy; then
  echo "Deploy healthy: $DEPLOY_IMAGE"
else
  echo "Deploy failed; restoring previous application image"
  printf 'services:\n  app:\n    image: "%s"\n' "$rollback" > "$override"
  "${compose[@]}" up -d --no-deps --no-build --pull never app && healthy || echo "Rollback requires operator intervention"
  exit 1
fi
