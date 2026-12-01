# Bazel Lint

This directory illustrates running linters as [Bazel](https://bazel.build) tests,
without any external Bazel modules. The linters are the locally installed ones,
found on `PATH`:

- [ruff](https://docs.astral.sh/ruff/) for Python (`test.py`)
- [rumdl](https://github.com/rvben/rumdl) for Markdown (`*.md`)

A small repository rule (`local_tool.bzl`) wraps each binary as a Bazel target,
so the binary is an input of its test: a different linter version makes Bazel
rerun the test instead of serving a cached result. This is not hermetic, since
the versions depend on the machine. The flake pins them via `flake.lock`.

The following commands can be used to illustrate its usage. Make sure you have
`nix` with flakes enabled, or `bazel`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop        # Shell with bazel, ruff and rumdl
make lint          # Run all linters (bazel test //...)
make lint-python   # Only ruff (bazel test //:ruff)
make lint-markdown # Only rumdl (bazel test //:rumdl)
```
