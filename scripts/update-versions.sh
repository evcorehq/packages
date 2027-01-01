#!/usr/bin/env bash
# Writes the latest release of each repository in versions.txt, and the latest
# commit of main that passed its tests in preview.txt. A release in progress has
# no checksums yet, so it waits for the next run. It needs gh.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

new="$(mktemp)"
trap 'rm -f "${new}"' EXIT

while read -r repository version; do
  latest="$(gh api "repos/${repository}/releases/latest" --jq \
    'select(any(.assets[]; .name == "checksums.txt.sigstore.json")) | .tag_name')"
  echo "${repository} ${latest:-${version}}" >>"${new}"
done <versions.txt

cat "${new}" >versions.txt

: >"${new}"
while read -r repository workflow commit; do
  latest="$(gh api --method GET \
    "repos/${repository}/actions/workflows/${workflow}/runs" \
    -f branch=main -f event=push -f status=success -F per_page=1 \
    --jq '.workflow_runs[].head_sha')"
  echo "${repository} ${workflow} ${latest:-${commit}}" >>"${new}"
done <preview.txt

cat "${new}" >preview.txt
