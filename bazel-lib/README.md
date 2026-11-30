# Bazel Lib

This directory illustrates a reusable [Bazel](https://bazel.build) module that
other Bazel projects can import. It provides lint tests and fix steps as macros in `lint.bzl`:

- `ruff_test` lints Python files with [ruff](https://docs.astral.sh/ruff/)
- `ruff_format_test` checks that Python files are formatted with `ruff format`
- `rumdl_test` lints Markdown files with [rumdl](https://github.com/rvben/rumdl)
- `ruff_fix` (`ruff check --fix`, then `ruff format`) and `rumdl_fix` fix the
  same files in place, and `lint_fix` runs several fixes in parallel

The fix steps are run with `bazel run`, which sets `BUILD_WORKSPACE_DIRECTORY`
so they can write to the source tree. Running several of them in order or in
parallel uses `multirun` from
[rules_multirun](https://github.com/keith/rules_multirun), the module's only
Bazel dependency. `python.bzl` combines everything into a
single `python_project` macro.

The linters are the locally installed ones, found on `PATH` by the repository
rule in `local_tool.bzl`. See `../bazel-import` for a project that consumes this
module, and `../bazel-lint` for the same linters set up in a single project.

Usage from another module's `BUILD.bazel`:

```starlark
load("@sandbox_bazel_lib//:lint.bzl", "lint_fix", "ruff_fix", "ruff_test", "rumdl_fix", "rumdl_test")

ruff_test(name = "ruff")   # bazel test ruff: all **/*.py, config .ruff.toml
rumdl_test(name = "rumdl") # bazel test rumdl: all **/*.md, config .rumdl.toml
ruff_fix(name = "ruff_fix")
rumdl_fix(name = "rumdl_fix")
lint_fix(name = "fix", fixes = [":ruff_fix", ":rumdl_fix"]) # bazel run fix
```

The following commands lint this module's own files with its own macros. Make
sure you have `nix` with flakes enabled, or `bazel`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop # Shell with bazel, ruff and rumdl
make test   # bazel test //...
make fix    # bazel run rumdl_fix
```
