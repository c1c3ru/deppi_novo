#!/usr/bin/env bash
# Regression test using the actual readiness function and deterministic mocks.
set -euo pipefail
cd "$(dirname "$0")/.."
script=scripts/deploy-production-safe.sh
bash -n "$script"
source <(sed -n '/^healthy() {$/,/^}$/p' "$script")
url=http://127.0.0.1:4000
curl() {
  case "${*: -1}" in
    */health) printf '{"status":"ok"}' ;;
    */anais/expediente) printf '<html></html>' ;;
    *) return 22 ;;
  esac
}
healthy 1
curl() {
  case "${*: -1}" in
    */health) printf '{"status":"error"}' ;;
    *) return 0 ;;
  esac
}
sleep() { :; }
docker() { :; }
if healthy 0; then echo "Expected timeout failure"; exit 1; fi
echo "Readiness regression checks passed"
