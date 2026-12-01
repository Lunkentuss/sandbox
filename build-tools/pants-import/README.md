# Pants Import

This directory illustrates a [Pants](https://www.pantsbuild.org) project that imports lint
and fix rules from `../pants-lib`, the Pants counterpart of `../bazel-import`. `pants.toml`
loads pants-lib's `sandbox_lint` plugin from the sibling directory through `pythonpath`.
From another repository, check out pants-lib (e.g. as a git submodule) and point
`pythonpath` at its `pants-plugins` directory. The dev shell comes from the `pants-lib`
flake.

`BUILD` contains a single `python_project` call, which creates these targets:

| Target        | Command                   | What it does                              |
| ------------- | ------------------------- | ----------------------------------------- |
| `:hello`      | `pants run :hello`        | Runs `main.py` with the local `python3`   |
| `:smoke_test` | `pants test :smoke_test`  | Runs `main.py` as a test                  |
| `:sources`    |                           | All Python files, inputs of the test      |

Linting and fixing need no targets. `pants lint ::` runs ruff check, ruff format and rumdl
on all Python and Markdown files in parallel, and `pants fix ::` fixes them in place. This
project has no `.ruff.toml` or `.rumdl.toml`, so the tools use the default configs shipped
with `pants-lib`. Adding either file here overrides the default.

The following commands can be used to illustrate its usage. Make sure you have `nix` with
flakes enabled, or `pants`, `python3`, `ruff` and `rumdl` on `PATH`. The first run
downloads Pants and the Python it runs on.

```Makefile
nix develop # Shell with pants, python3, ruff and rumdl (from pants-lib)
make test   # Linters and smoke test (pants lint test ::)
make lint   # All linters, in parallel (pants lint ::)
make fix    # All fixes, in place (pants fix ::)
make run    # Run the program (pants run :hello)
```
