# Bazel Import

This directory illustrates a [Bazel](https://bazel.build) project that imports
build steps from another module, `../bazel-lib`, and uses them on its own files.
`BUILD.bazel` contains a single `python_project` call, which assumes a standard
layout (`main.py`, `**/*.py`, `**/*.md`, `.ruff.toml`, `.rumdl.toml`) and
creates these targets:

| Target                | What it does                          |
| --------------------- | ------------------------------------- |
| `//:hello`            | Runs `main.py` with `bazel run`       |
| `//:hello_smoke_test` | Runs `main.py` as a test              |
| `//:hello_ruff`       | Lints all Python files with ruff      |
| `//:hello_rumdl`      | Lints all Markdown files with rumdl   |
| `//:hello_test`       | Test suite with the three tests above |

`MODULE.bazel` depends on `sandbox_bazel_lib` and points it at the sibling
directory with `local_path_override`. A project in another repository would use
the commented-out `archive_override` instead, which fetches `bazel-lib` from
GitHub. The dev shell comes from the `bazel-lib` flake.

The following commands can be used to illustrate its usage. Make sure you have
`nix` with flakes enabled, or `bazel`, `python3`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop        # Shell with bazel, python3, ruff and rumdl (from bazel-lib)
make test          # Run, lint Python and lint Markdown (bazel test //:hello_test)
make lint-python   # Only ruff (bazel test //:hello_ruff)
make lint-markdown # Only rumdl (bazel test //:hello_rumdl)
make run           # Run the program (bazel run //:hello)
```
