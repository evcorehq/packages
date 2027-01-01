#!/usr/bin/env bash
# Downloads the .deb and .rpm files of the releases in versions.txt, and checks
# that the Release workflow of each repository made them. It needs gh and cosign.
#
# usage: scripts/fetch.sh <folder>
set -euo pipefail

[[ $# -eq 1 ]] || { echo "usage: scripts/fetch.sh <folder>" >&2; exit 2; }

mkdir -p "$1"
folder="$(cd "$1" && pwd)"
cd "$(dirname "${BASH_SOURCE[0]}")/.."

while read -r repository version; do
  work="$(mktemp -d)"
  gh release download "${version}" --repo "${repository}" --dir "${work}" \
    --pattern '*.deb' --pattern '*.rpm' --pattern 'checksums.txt*'

  cosign verify-blob "${work}/checksums.txt" \
    --bundle "${work}/checksums.txt.sigstore.json" \
    --certificate-identity "https://github.com/${repository}/.github/workflows/release.yml@refs/tags/${version}" \
    --certificate-oidc-issuer https://token.actions.githubusercontent.com

  # Each package must be in the list, and have the checksum that it has there.
  (
    cd "${work}"
    for package in *.deb *.rpm; do
      awk -v file="${package}" '$2 == file' checksums.txt \
        | sha256sum --check --strict
    done
  )
  mv "${work}"/*.deb "${work}"/*.rpm "${folder}/"
  rm -rf "${work}"
done <versions.txt
