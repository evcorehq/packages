#!/usr/bin/env bash
# Builds the web site with the repositories: deb/ for apt, and rpm/ and
# rpm-preview/ for dnf and zypper. It signs them with the only secret key in the
# GnuPG home folder. It needs apt-ftparchive, createrepo_c, rpmsign and gpg.
#
# The folder with packages has a folder for each channel: stable and preview.
#
# usage: scripts/build.sh <folder with packages> <site folder> [base URL]
set -euo pipefail

[[ $# -eq 2 || $# -eq 3 ]] || {
  echo "usage: scripts/build.sh <folder with packages> <site folder> [base URL]" >&2
  exit 2
}

packages="$(cd "$1" && pwd)"
mkdir -p "$2"
site="$(cd "$2" && pwd)"
url="${3:-https://evcorehq.github.io/packages}"
source="$(cd "$(dirname "${BASH_SOURCE[0]}")/../site" && pwd)"

key="$(gpg --batch --with-colons --list-secret-keys \
  | awk -F: '$1 == "fpr" { print $10; exit }')"
[[ -n "${key}" ]] || { echo "no secret key to sign with" >&2; exit 1; }

for file in "${source}"/*; do
  sed "s|@URL@|${url}|g" "${file}" >"${site}/$(basename "${file}")"
done
gpg --batch --armor --export "${key}" >"${site}/evcorehq.asc"

# What an earlier run left there.
rm -rf "${site}/deb" "${site}/rpm" "${site}/rpm-preview"

for channel in stable preview; do
  mkdir -p "${site}/deb/pool/${channel}"
  cp "${packages}/${channel}"/*.deb "${site}/deb/pool/${channel}/"
  cd "${site}/deb"
  for architecture in amd64 arm64; do
    index="dists/${channel}/main/binary-${architecture}"
    mkdir -p "${index}"
    # The packages for every architecture are in each index too.
    apt-ftparchive --arch "${architecture}" packages "pool/${channel}" \
      >"${index}/Packages"
    gzip --keep --no-name "${index}/Packages"
  done
  apt-ftparchive \
    -o APT::FTPArchive::Release::Origin=evcorehq \
    -o APT::FTPArchive::Release::Label=evcorehq \
    -o APT::FTPArchive::Release::Suite="${channel}" \
    -o APT::FTPArchive::Release::Codename="${channel}" \
    -o APT::FTPArchive::Release::Architectures="amd64 arm64" \
    -o APT::FTPArchive::Release::Components=main \
    release "dists/${channel}" >"${site}/Release"
  mv "${site}/Release" "dists/${channel}/Release"
  gpg --batch --local-user "${key}" --clearsign \
    --output "dists/${channel}/InRelease" "dists/${channel}/Release"

  rpm="${site}/rpm"
  [[ "${channel}" == stable ]] || rpm+="-${channel}"
  mkdir -p "${rpm}"
  cp "${packages}/${channel}"/*.rpm "${rpm}/"
  cd "${rpm}"
  rpmsign --define "_gpg_name ${key}" --addsign ./*.rpm >/dev/null
  createrepo_c --quiet .
  gpg --batch --local-user "${key}" --armor --detach-sign repodata/repomd.xml
done

# GitHub Pages serves at most 1 GB.
size="$(du --summarize --block-size=1M "${site}" | cut -f1)"
echo "the site has ${size} MB"
((size < 1000)) || { echo "the site is too large for GitHub Pages" >&2; exit 1; }
