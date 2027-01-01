#!/usr/bin/env bash
# Builds the web site with the two repositories: deb/ for apt, and rpm/ for dnf
# and zypper. It signs them with the only secret key in the GnuPG home folder.
# It needs apt-ftparchive, createrepo_c, rpmsign and gpg.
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
rm -rf "${site}/deb" "${site}/rpm"

mkdir -p "${site}/deb/pool"
cp "${packages}"/*.deb "${site}/deb/pool/"
cd "${site}/deb"
for architecture in amd64 arm64; do
  index="dists/stable/main/binary-${architecture}"
  mkdir -p "${index}"
  # The packages for every architecture are in each index too.
  apt-ftparchive --arch "${architecture}" packages pool >"${index}/Packages"
  gzip --keep --no-name "${index}/Packages"
done
apt-ftparchive \
  -o APT::FTPArchive::Release::Origin=evcorehq \
  -o APT::FTPArchive::Release::Label=evcorehq \
  -o APT::FTPArchive::Release::Suite=stable \
  -o APT::FTPArchive::Release::Codename=stable \
  -o APT::FTPArchive::Release::Architectures="amd64 arm64" \
  -o APT::FTPArchive::Release::Components=main \
  release dists/stable >"${site}/Release"
mv "${site}/Release" dists/stable/Release
gpg --batch --local-user "${key}" --clearsign \
  --output dists/stable/InRelease dists/stable/Release

mkdir -p "${site}/rpm"
cp "${packages}"/*.rpm "${site}/rpm/"
cd "${site}/rpm"
rpmsign --define "_gpg_name ${key}" --addsign ./*.rpm >/dev/null
createrepo_c --quiet .
gpg --batch --local-user "${key}" --armor --detach-sign repodata/repomd.xml

# GitHub Pages serves at most 1 GB.
size="$(du --summarize --block-size=1M "${site}" | cut -f1)"
echo "the site has ${size} MB"
((size < 1000)) || { echo "the site is too large for GitHub Pages" >&2; exit 1; }
