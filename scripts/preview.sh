#!/usr/bin/env bash
# Prints the projects of preview.txt as JSON, for the workflow Preview packages.
# It needs jq.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
jq -Rnc '[inputs | split(" ") | {repository: .[0], commit: .[2]}]' preview.txt
