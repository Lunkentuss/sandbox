#!/usr/bin/env bash
# Usage: lint_test.sh <linter binary> <linter args...>
# Runs from the runfiles root, where the data files listed in BUILD.bazel live.
# The test fails if the linter exits non-zero.
set -euo pipefail

linter="$1"
shift

"$linter" --version
exec "$linter" "$@"
