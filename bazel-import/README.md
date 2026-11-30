# Bazel Import

This directory illustrates a [Bazel](https://bazel.build) project that imports
lint tests from another module, `../bazel-lib`, and uses them on its own files:

- `//:ruff` lints all Python files (`main.py`, `app/*.py`)
- `//:rumdl` lints all Markdown files (`README.md`, `app/NOTES.md`)

`MODULE.bazel` depends on `sandbox_bazel_lib` and points it at the sibling
directory with `local_path_override`. A project in another repository would use
the commented-out `archive_override` instead, which fetches `bazel-lib` from
GitHub. `BUILD.bazel` loads the macros and gives them this project's files and
config. The dev shell comes from the `bazel-lib` flake.

The following commands can be used to illustrate its usage. Make sure you have
`nix` with flakes enabled, or `bazel`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop        # Shell with bazel, ruff and rumdl (from bazel-lib)
make lint          # Run all linters (bazel test //...)
make lint-python   # Only ruff (bazel test //:ruff)
make lint-markdown # Only rumdl (bazel test //:rumdl)
make run           # Run the program
```
