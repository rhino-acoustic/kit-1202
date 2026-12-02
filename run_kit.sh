#!/bin/sh
# run_kit.sh <16k mono wav> [out dir] - macOS wrapper for ./kit/run.sh
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
exec "$HERE/kit/run.sh" "$@"
