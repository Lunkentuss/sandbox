# Bazel Import

This directory illustrates a [Bazel](https://bazel.build) project that imports
build steps from another module, `../bazel-lib`, and uses them on its own files.
`BUILD.bazel` contains a single `python_project` call, which assumes a standard
layout (`main.py`, `**/*.py`, `**/*.md`, `.ruff.toml`, `.rumdl.toml`) and
creates these targets:

| Target          | Command                 | What it does                        |
| --------------- | ----------------------- | ----------------------------------- |
| `//:hello`      | `bazel run hello`       | Runs `main.py`                      |
| `//:smoke_test` | `bazel test smoke_test` | Runs `main.py` as a test            |
| `//:ruff`       | `bazel test ruff`       | Lints all Python files with ruff    |
| `//:rumdl`      | `bazel test rumdl`      | Lints all Markdown files with rumdl |
| `//:ruff_fix`   | `bazel run ruff_fix`    | Fixes Python files in place         |
| `//:rumdl_fix`  | `bazel run rumdl_fix`   | Fixes Markdown files in place       |
| `//:fix`        | `bazel run fix`         | Runs both fixes                     |

`bazel test //...` runs all three tests. The fix steps write to the source files, so
they are `bazel run` targets rather than tests.

`MODULE.bazel` depends on `sandbox_bazel_lib` and points it at the sibling
directory with `local_path_override`. A project in another repository would use
the commented-out `archive_override` instead, which fetches `bazel-lib` from
GitHub. The dev shell comes from the `bazel-lib` flake.

The following commands can be used to illustrate its usage. Make sure you have
`nix` with flakes enabled, or `bazel`, `python3`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop        # Shell with bazel, python3, ruff and rumdl (from bazel-lib)
make test          # Run, lint Python and lint Markdown (bazel test //...)
make lint-python   # Only ruff (bazel test //:ruff)
make lint-markdown # Only rumdl (bazel test //:rumdl)
make fix           # Fix Python and Markdown in place (bazel run fix)
make run           # Run the program (bazel run //:hello)
```
