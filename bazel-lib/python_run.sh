#!/usr/bin/env bash
# Usage: python_run.sh <python3 binary> <main.py> [program args...]
# Runs from the runfiles root, where the sources listed in the target live, so
# `import` works relative to the package root. -B: no __pycache__ in runfiles.
set -euo pipefail

python="$1"
shift

exec "$python" -B "$@"
