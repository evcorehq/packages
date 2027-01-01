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

for image in "${images[@]}"; do
  echo "--- ${image}"
  case "${image}" in
    debian:* | ubuntu:*)
      commands="apt-get update -qq
        apt-get install -y -qq ca-certificates curl >/dev/null
        curl -fsSLo /etc/apt/keyrings/evcorehq.asc ${url}/evcorehq.asc
        curl -fsSLo /etc/apt/sources.list.d/evcorehq.sources ${url}/evcorehq.sources
        apt-get update -qq
        apt-get install -y -qq --no-install-recommends ocpp octane"
      ;;
    *)
      commands="curl -fsSLo /etc/yum.repos.d/evcorehq.repo ${url}/evcorehq.repo
        dnf install -y -q --disablerepo='*' --enablerepo=evcorehq ocpp octane"
      ;;
  esac
  docker run --rm --network host --env DEBIAN_FRONTEND=noninteractive "${image}" \
    bash -euc "${commands}
      test -x /usr/bin/ocpp -a -x /usr/bin/ocpp-gateway -a -s /etc/ocpp/ocpp.env
      octane --version"
done
echo "passed"
