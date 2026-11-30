#!/usr/bin/env bash
# Usage (via bazel run): fix.sh <linter> <args...>
#
# Runs the linter in the source tree, so fixes rewrite the real files rather
# than the read-only copies in runfiles. The linter path is resolved in runfiles
# first; file and config paths are relative to the workspace root.
set -euo pipefail

if [[ -z "${BUILD_WORKSPACE_DIRECTORY:-}" ]]; then
  echo "fix.sh must be started with 'bazel run', which sets BUILD_WORKSPACE_DIRECTORY" >&2
  exit 1
fi

linter="$(realpath "$1")"
shift

cd "$BUILD_WORKSPACE_DIRECTORY"
exec "$linter" "$@"
