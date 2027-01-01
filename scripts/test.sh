#!/usr/bin/env bash
# Serves a site on this host, and installs every package from it with the commands
# of the README, on clean containers. It needs Docker and python3.
#
# usage: scripts/test.sh <site folder> [image...]
#
# The site must have the base URL http://localhost:8099.
set -euo pipefail

[[ $# -ge 1 ]] || { echo "usage: scripts/test.sh <site folder> [image...]" >&2; exit 2; }

site="$1"
shift
images=("$@")
((${#images[@]})) || images=(debian:13 ubuntu:24.04 rockylinux/rockylinux:9)
url=http://localhost:8099

python3 -m http.server 8099 --bind 127.0.0.1 --directory "${site}" >/dev/null 2>&1 &
server=$!
trap 'kill "${server}"' EXIT
curl --silent --fail --retry 10 --retry-connrefused --retry-delay 1 \
  --output /dev/null "${url}/evcorehq.asc"

# run <image> <commands>
run() {
  docker run --rm --network host --env DEBIAN_FRONTEND=noninteractive "$1" \
    bash -euc "$2"
}

# evcore and ocpp hold the same engine, so each channel gets its own container.
for image in "${images[@]}"; do
  echo "--- ${image}"
  case "${image}" in
    debian:* | ubuntu:*)
      add="apt-get update -qq
        apt-get install -y -qq ca-certificates curl >/dev/null
        curl -fsSLo /etc/apt/keyrings/evcorehq.asc ${url}/evcorehq.asc
        curl -fsSLo /etc/apt/sources.list.d/evcorehq.sources ${url}/evcorehq.sources"
      preview="curl -fsSLo /etc/apt/sources.list.d/evcorehq-preview.sources ${url}/evcorehq-preview.sources"
      install="apt-get update -qq
        apt-get install -y -qq --no-install-recommends"
      ;;
    *)
      add="curl -fsSLo /etc/yum.repos.d/evcorehq.repo ${url}/evcorehq.repo"
      preview="curl -fsSLo /etc/yum.repos.d/evcorehq-preview.repo ${url}/evcorehq-preview.repo
        dnf module enable -y -q postgresql:16"
      install="dnf install -y -q"
      ;;
  esac
  run "${image}" "${add}
    ${install} ocpp octane
    test -x /usr/bin/ocpp-gateway -a -s /etc/ocpp/ocpp.env
    octane --version"
  # Without systemd, the services do not start here. The projects test that.
  run "${image}" "${add}
    ${preview}
    ${install} evcore evcore-zitadel virtual-evse
    test -x /usr/lib/evcore/csms -a -x /usr/lib/evcore/zitadel
    vevse --version"
done
echo "passed"
