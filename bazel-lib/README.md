# Bazel Lib

This directory illustrates a reusable [Bazel](https://bazel.build) module that
other Bazel projects can import. It provides lint tests as macros in `lint.bzl`:

- `ruff_test` lints Python files with [ruff](https://docs.astral.sh/ruff/)
- `rumdl_test` lints Markdown files with [rumdl](https://github.com/rvben/rumdl)

The linters are the locally installed ones, found on `PATH` by the repository
rule in `local_tool.bzl`. See `../bazel-import` for a project that consumes this
module, and `../bazel-lint` for the same linters set up in a single project.

Usage from another module's `BUILD.bazel`:

```starlark
load("@sandbox_bazel_lib//:lint.bzl", "ruff_test", "rumdl_test")

ruff_test(name = "ruff", srcs = glob(["**/*.py"]), config = ".ruff.toml")
rumdl_test(name = "rumdl", srcs = glob(["**/*.md"]), config = ".rumdl.toml")
```

The following commands lint this module's own files with its own macros. Make
sure you have `nix` with flakes enabled, or `bazel`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop # Shell with bazel, ruff and rumdl
make test   # bazel test //...
```
