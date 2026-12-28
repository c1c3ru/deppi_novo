#!/usr/bin/env bash
# Runs the real monitor against fake curl and gh commands.
set -euo pipefail
script=$(cd "$(dirname "$0")" && pwd)/monitor-site.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
cat > "$tmp/bin/curl" <<'MOCK'
#!/usr/bin/env bash
n=$(($(cat "$TMP/n" 2>/dev/null || echo 0) + 1)); echo "$n" > "$TMP/n"
(( n > FAILURES )) || exit 22
echo '{"status":"ok"}'
MOCK
cat > "$tmp/bin/gh" <<'MOCK'
#!/usr/bin/env bash
if [[ "$*" == *"-X GET"* ]]; then echo "$ISSUES"; else echo "$*" >> "$TMP/writes"; fi
MOCK
chmod +x "$tmp/bin/"*

run() { # curl-failures open-issues
  rm -f "$tmp/n"; : > "$tmp/writes"; status=0
  TMP="$tmp" FAILURES=$1 ISSUES=$2 WAIT_SECONDS=0 GITHUB_REPOSITORY=o/r GITHUB_REPOSITORY_OWNER=o \
    PATH="$tmp/bin:$PATH" bash "$script" > "$tmp/out" 2>&1 || status=$?
}
fail() { echo "FAILED: $1"; cat "$tmp/out" "$tmp/writes"; exit 1; }
open='[{"number":3,"title":"Outra"},{"number":7,"title":"Site do DEPPI fora do ar"}]'

run 99 '[]'
[[ $status == 1 ]] && grep -q 'repos/o/r/issues -f title=Site do DEPPI fora do ar' "$tmp/writes" || fail "outage must open an issue"
run 99 "$open"
[[ $status == 1 && ! -s "$tmp/writes" ]] || fail "ongoing outage must not open a second issue"
run 2 '[]'
[[ $status == 0 && ! -s "$tmp/writes" ]] || fail "a brief glitch must not alert"
run 0 "$open"
[[ $status == 0 ]] && grep -q 'PATCH repos/o/r/issues/7 -f state=closed' "$tmp/writes" || fail "recovery must close the issue"
echo "Monitor checks passed"
