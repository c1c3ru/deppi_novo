#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
# Existing installation only. Never initialize a new database or delete volumes.
root=${DEPPI_ROOT:-/home/deppi/deppi_novo}
cd "$root"
test -s .env
docker compose version >/dev/null
exec 9>"$root/.production-deploy.lock"
flock -n 9 || { echo "Deploy already running"; exit 1; }
[[ "${DEPLOY_IMAGE:-}" =~ ^ghcr\.io/[a-z0-9._/-]+@sha256:[a-f0-9]{64}$ ]] || { echo "Expected immutable GHCR image"; exit 1; }
# Looked up by name: some Compose versions make "ps app" fail when it has no container.
app=$(docker ps -q --filter 'name=^/?deppi-app$')
db=$(docker compose ps -q postgres)
[[ -n "$db" ]] || { echo "Existing running database required"; exit 1; }
# An unclean host shutdown can corrupt the container metadata, and Docker then
# drops the container (17/12/2026 outage). Recreate the app in that case only:
# a container that exists but is stopped may have been stopped on purpose.
recovery=false
specs=("$db:/var/lib/postgresql/data")
if [[ -n "$app" ]]; then
  specs+=("$app:/app/uploads")
else
  stopped=$(docker ps -a -q --filter 'name=^/?deppi-app$')
  [[ -z "$stopped" ]] || { echo "App container exists but is not running; start it manually"; exit 1; }
  # Without the original volume, Compose would silently create an empty one.
  project=$(docker inspect --format '{{index .Config.Labels "com.docker.compose.project"}}' "$db")
  [[ -n "$project" ]] && docker volume inspect "${project}_uploads" >/dev/null || { echo "Uploads volume missing"; exit 1; }
  recovery=true
  echo "::warning::App container missing; recreating it"
fi
# Fail closed unless uploads and PostgreSQL actually use named volumes.
for spec in "${specs[@]}"; do
  id=${spec%%:*}; dest=${spec#*:}
  docker inspect --format '{{range .Mounts}}{{println .Type .Destination}}{{end}}' "$id" | grep -Fx "volume $dest" >/dev/null || { echo "Persistent mount missing: $dest"; exit 1; }
done
if [[ "$recovery" == true ]]; then
  # No running image to preserve: fall back to the newest one saved by a deploy.
  rollback=$(docker image ls --format '{{.Repository}}:{{.Tag}}' deppi-local-rollback | sort | tail -n 1)
else
  old=$(docker inspect --format '{{.Image}}' "$app")
  rollback="deppi-local-rollback:$(date +%Y%m%d%H%M%S)"
  docker image tag "$old" "$rollback"
fi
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
[[ "$recovery" == true ]] || healthy 60 || { echo "Current application unhealthy; aborting before recreation"; exit 1; }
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
  [[ -n "$rollback" ]] || { echo "Deploy failed and no rollback image exists; operator intervention required"; exit 1; }
  echo "Deploy failed; restoring previous application image"
  printf 'services:\n  app:\n    image: "%s"\n' "$rollback" > "$override"
  "${compose[@]}" up -d --no-deps --no-build --pull never app && healthy || echo "Rollback requires operator intervention"
  exit 1
fi
