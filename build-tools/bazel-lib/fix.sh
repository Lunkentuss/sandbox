#!/usr/bin/env bash
# Usage (via bazel run): fix.sh <linter> <args...>
#
# Runs the linter in the source tree, so fixes rewrite the real files rather
# than the read-only copies in runfiles. The linter and the --config file are
# resolved in runfiles first (the config may be a default from bazel-lib, which
# is not in the source tree); file paths are relative to the workspace root.
set -euo pipefail

if [[ -z "${BUILD_WORKSPACE_DIRECTORY:-}" ]]; then
  echo "fix.sh must be started with 'bazel run', which sets BUILD_WORKSPACE_DIRECTORY" >&2
  exit 1
fi

linter="$(realpath "$1")"
shift

args=()
while [[ $# -gt 0 ]]; do
  if [[ "$1" == "--config" && $# -gt 1 ]]; then
    args+=("$1" "$(realpath "$2")")
    shift 2
  else
    args+=("$1")
    shift
  fi
done

cd "$BUILD_WORKSPACE_DIRECTORY"
exec "$linter" "${args[@]}"
