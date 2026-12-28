#!/usr/bin/env bash
# Runs the real deploy script against a fake Docker CLI, covering a missing app container.
set -euo pipefail
script=$(cd "$(dirname "$0")" && pwd)/deploy-production-safe.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/root" "$tmp/home"
echo "X=1" > "$tmp/root/.env"
cat > "$tmp/bin/docker" <<'MOCK'
#!/usr/bin/env bash
echo "docker $*" >> "$CALLS"
case "$*" in
  "compose ps -q postgres") echo db ;;
  "ps -q --filter name="*) if [[ "$APP" == running ]]; then echo app; fi ;;
  "ps -a -q --filter name="*) if [[ "$APP" != missing ]]; then echo app; fi ;;
  "volume inspect deppi_novo_uploads") [[ "$VOLUME" == yes ]] ;;
  *compose.project*) echo deppi_novo ;;
  *".Mounts"*) printf 'volume /app/uploads\nvolume /var/lib/postgresql/data\n' ;;
  *"{{.Image}}"*) echo sha256:old ;;
  "image ls"*) printf '%s' "$ROLLBACKS" ;;
  *" -f "*" up -d "*)
    override=$(sed -E 's/.* -f ([^ ]+) up .*/\1/' <<< "$*")
    grep image: "$override" >> "$CALLS"
    if grep -q "$BAD_IMAGE" "$override"; then exit 1; fi ;;
  *pg_dump*) echo dump ;;
esac
exit $?
MOCK
cat > "$tmp/bin/curl" <<'MOCK'
#!/usr/bin/env bash
echo '{"status":"ok"}'
MOCK
chmod +x "$tmp/bin/"*
image="ghcr.io/x/deppi@sha256:$(printf 'a%.0s' {1..64})"

run() { # app volume rollback-images image-that-fails
  : > "$tmp/calls"
  status=0
  APP=$1 VOLUME=$2 ROLLBACKS=$3 BAD_IMAGE=${4:-none} CALLS="$tmp/calls" \
    DEPPI_ROOT="$tmp/root" HOME="$tmp/home" DEPLOY_IMAGE="$image" PRODUCTION_URL= \
    PATH="$tmp/bin:$PATH" bash "$script" > "$tmp/out" 2>&1 || status=$?
}
fail() { echo "FAILED: $1"; cat "$tmp/out" "$tmp/calls"; exit 1; }
started() { grep -q ' up -d ' "$tmp/calls"; }

run missing yes ""
[[ $status == 0 ]] && started || fail "missing app must be recreated"
ls "$tmp/home/deppi-deploy-backups/"*.dump >/dev/null || fail "recovery must back up the database first"

run missing no ""
[[ $status != 0 ]] && ! started || fail "must not start with an empty uploads volume"

run stopped yes ""
[[ $status != 0 ]] && ! started || fail "must not restart an app stopped on purpose"

saved=$'deppi-local-rollback:20261216102714\ndeppi-local-rollback:20261217051820\n'
run missing yes "$saved" "$image"
[[ $status != 0 ]] && tail -n 5 "$tmp/calls" | grep -q 'image: "deppi-local-rollback:20261217051820"' || fail "failed recovery must use the newest saved image"

run missing yes "" "$image"
[[ $status != 0 && $(grep -c ' up -d ' "$tmp/calls") == 1 ]] || fail "failed recovery without a saved image must stop"

run running yes ""
[[ $status == 0 ]] && grep -q 'image tag sha256:old' "$tmp/calls" || fail "normal deploy must keep the running image for rollback"
echo "Deploy recovery checks passed"
