#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")"
case "${1:-}" in
    --help) echo 'Usage: ./clean.sh (remove build scratch, keeping out/)'; exit;;
    '') ;;
    *) exit 2;;
esac
[[ -d .build ]] || exit 0
exec 9>.build/lock
flock -n 9 || { echo 'A build is running.' >&2; exit 1; }
sudo find "$PWD/.build" -mindepth 1 -maxdepth 1 -type d -name 'build.*' -exec rm -rf --one-file-system -- {} +
