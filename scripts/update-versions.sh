#!/usr/bin/env bash
# Writes the latest release of each repository in versions.txt. A release in
# progress has no checksums yet, so it waits for the next run. It needs gh.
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
