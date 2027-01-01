#!/usr/bin/env bash
# Creates the key that signs the repositories, and gives it to the Publish
# workflow. Run it once, on your own computer. It needs gpg and gh.
#
# A new key makes every user download evcorehq.asc again, so keep the file that
# this script leaves in a safe place, such as a password manager.
set -euo pipefail

repository=evcorehq/packages
backup="${HOME}/evcorehq-packages-key.asc"

[[ ! -e "${backup}" ]] || { echo "${backup} exists already" >&2; exit 1; }

GNUPGHOME="$(mktemp -d)"
export GNUPGHOME
trap 'gpgconf --kill gpg-agent; rm -rf "${GNUPGHOME}"' EXIT

gpg --batch --quiet --pinentry-mode loopback --passphrase '' \
  --quick-generate-key 'evcorehq packages' rsa4096 sign never
(
  umask 077
  gpg --batch --armor --export-secret-keys >"${backup}"
)
gh secret set SIGNING_KEY --repo "${repository}" --env github-pages <"${backup}"

echo "The key is in the secret SIGNING_KEY. Move ${backup} to a safe place."
