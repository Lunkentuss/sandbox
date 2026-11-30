# Bazel Import

This directory illustrates a [Bazel](https://bazel.build) project that imports
build steps from another module, `../bazel-lib`, and uses them on its own files.
`BUILD.bazel` contains a single `python_project` call, which assumes a standard
layout (`main.py`, `**/*.py`, `**/*.md`) and creates these targets:

| Target                | Command                       | What it does                          |
| --------------------- | ----------------------------- | ------------------------------------- |
| `//:hello`            | `bazel run hello`             | Runs `main.py`                        |
| `//:smoke_test`       | `bazel test smoke_test`       | Runs `main.py` as a test              |
| `//:lint_ruff`        | `bazel test lint_ruff`        | Lints Python files with ruff          |
| `//:lint_ruff_format` | `bazel test lint_ruff_format` | Checks Python formatting              |
| `//:lint_rumdl`       | `bazel test lint_rumdl`       | Lints Markdown files with rumdl       |
| `//:lint`             | `bazel test lint`             | Runs all `lint_*` tests, in parallel  |
| `//:fix_ruff`         | `bazel run fix_ruff`          | Fixes and formats Python in place     |
| `//:fix_rumdl`        | `bazel run fix_rumdl`         | Fixes Markdown in place               |
| `//:fix`              | `bazel run fix`               | Runs all `fix_*` targets, in parallel |

This project has no `.ruff.toml` or `.rumdl.toml`, so the linters use the default
configs shipped with `bazel-lib`. Adding either file here overrides the default.

`bazel test //...` runs all tests, including the smoke test. The fix steps write
to the source files, so they are `bazel run` targets rather than tests.

`MODULE.bazel` depends on `sandbox_bazel_lib` and points it at the sibling
directory with `local_path_override`. A project in another repository would use
the commented-out `archive_override` instead, which fetches `bazel-lib` from
GitHub. The dev shell comes from the `bazel-lib` flake.

The following commands can be used to illustrate its usage. Make sure you have
`nix` with flakes enabled, or `bazel`, `python3`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop        # Shell with bazel, python3, ruff and rumdl (from bazel-lib)
make test          # All tests: smoke test and lint (bazel test //...)
make lint          # All lint tests (bazel test lint)
make fix           # All fixes, in place (bazel run fix)
make run           # Run the program (bazel run //:hello)
```
