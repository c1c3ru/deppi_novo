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
# Local readiness does not depend on public DNS or the external proxy.
url=http://127.0.0.1:4000
healthy() {
  local timeout="${1:-600}" deadline status
  deadline=$((SECONDS + timeout))
  while (( SECONDS < deadline )); do
    # /health is the actual backend endpoint. /api/health returns 404.
    if curl --max-time 5 -fsS "$url/health" 2>/dev/null |
       python3 -c 'import json,sys; sys.exit(0 if json.load(sys.stdin).get("status") == "ok" else 1)' 2>/dev/null &&
       curl --max-time 5 -fsS "$url/anais/expediente" >/dev/null 2>&1; then
      echo "Application readiness confirmed"
      return 0
    fi
    sleep 10
  done
  echo "Readiness timeout after ${timeout}s"
  docker compose ps -a app || true
  docker logs --tail 80 deppi-app || true
  return 1
}
# Refuse to replace an unhealthy baseline; allow a short check of the running app.
healthy 60 || { echo "Current application unhealthy; aborting before recreation"; exit 1; }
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
  if [[ -n "${PRODUCTION_URL:-}" ]]; then
    public_url=${PRODUCTION_URL%/}
    if ! curl --max-time 15 -fsS "$public_url/health" >/dev/null || ! curl --max-time 15 -fsS "$public_url/anais/expediente" >/dev/null; then
      echo "::warning::Local application healthy, but public URL validation failed; investigate external proxy. No automatic rollback for external-only failure."
    fi
  fi
else
  echo "Deploy failed; restoring previous application image"
  printf 'services:\n  app:\n    image: "%s"\n' "$rollback" > "$override"
  "${compose[@]}" up -d --no-deps --no-build --pull never app && healthy || echo "Rollback requires operator intervention"
  exit 1
fi
