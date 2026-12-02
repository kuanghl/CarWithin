#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "$0")/.." && pwd)"
work_dir="$(mktemp -d /private/tmp/carwithin-yadea.XXXXXX)"
trap 'rm -rf "$work_dir"' EXIT
swiftc -swift-version 5 \
  "$project_root/App/YadeaProtocol.swift" \
  "$project_root/Tools/YadeaProtocolSmoke.swift" \
  -o "$work_dir/yadea-test"
"$work_dir/yadea-test"
