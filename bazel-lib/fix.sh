#!/usr/bin/env bash
# Usage (via bazel run): fix.sh <linter> <args...> [--- <linter> <args...>]...
#
# Runs each linter command in the source tree, so --fix rewrites the real files
# rather than the read-only copies in runfiles. The linter paths are resolved in
# runfiles first; file and config paths are relative to the workspace root.
# Runs every command, and exits non-zero if any of them left unfixed issues.
set -uo pipefail

if [[ -z "${BUILD_WORKSPACE_DIRECTORY:-}" ]]; then
  echo "fix.sh must be started with 'bazel run', which sets BUILD_WORKSPACE_DIRECTORY" >&2
  exit 1
fi

status=0

run() {
  local linter
  linter="$(realpath "$1")"
  shift
  (cd "$BUILD_WORKSPACE_DIRECTORY" && "$linter" "$@") || status=1
}

command=()
for arg in "$@"; do
  if [[ "$arg" == "---" ]]; then
    run "${command[@]}"
    command=()
  else
    command+=("$arg")
  fi
done
if [[ ${#command[@]} -gt 0 ]]; then
  run "${command[@]}"
fi

exit "$status"
