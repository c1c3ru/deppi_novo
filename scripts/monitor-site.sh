#!/usr/bin/env bash
# Opens a GitHub issue when the public site is down and closes it on recovery.
# Runs outside the server (GitHub Actions), so it still works when the server is off.
set -euo pipefail
site=${SITE_URL:-https://deppi.maracanau.ifce.edu.br}
attempts=${ATTEMPTS:-3}
wait_seconds=${WAIT_SECONDS:-60}
title="Site do DEPPI fora do ar"

site_ok() {
  curl --max-time 20 -fsS "$site/health" | jq -e '.status == "ok"' >/dev/null &&
    curl --max-time 20 -fsS "$site/api/revista/edicoes" >/dev/null
}

up=false
for ((i = 1; i <= attempts; i++)); do
  if site_ok; then up=true; break; fi
  if (( i < attempts )); then sleep "$wait_seconds"; fi
done

# Only issues opened by this workflow count, so nobody else can silence the alert.
issue=$(gh api -X GET "repos/$GITHUB_REPOSITORY/issues" -f state=open -f 'creator=github-actions[bot]' -F per_page=100 |
  jq -r --arg title "$title" '[.[] | select(.title == $title) | .number][0] // empty')

if [[ "$up" == true ]]; then
  echo "Site is up"
  if [[ -n "$issue" ]]; then
    gh api "repos/$GITHUB_REPOSITORY/issues/$issue/comments" -f body="O site voltou a responder. Fechando automaticamente." >/dev/null
    gh api -X PATCH "repos/$GITHUB_REPOSITORY/issues/$issue" -f state=closed >/dev/null
  fi
  exit 0
fi

echo "::error::Site is down"
if [[ -z "$issue" ]]; then
  body="O site $site não respondeu a $attempts verificações seguidas.

Se o servidor estiver ligado, veja \"Site fora do ar\" em docs/deploy/PRODUCAO_SEGURA.md. Esta issue fecha sozinha quando o site voltar."
  gh api "repos/$GITHUB_REPOSITORY/issues" -f title="$title" -f body="$body" -f "assignees[]=$GITHUB_REPOSITORY_OWNER" >/dev/null
fi
exit 1
