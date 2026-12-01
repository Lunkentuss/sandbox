# Buck2 Lib

This directory illustrates a reusable [Buck2](https://buck2.build) cell that other
Buck2 projects can import. It provides lint tests and fix steps as rules and macros
in `lint.bzl`:

- `ruff_test` lints Python files with [ruff](https://docs.astral.sh/ruff/)
- `ruff_format_test` checks that Python files are formatted with `ruff format`
- `rumdl_test` lints Markdown files with [rumdl](https://github.com/rvben/rumdl)
- `lint_suite` is a target whose `buck2 test` runs the given lint tests in parallel
- `ruff_fix` (`ruff check --fix`, then `ruff format`) and `rumdl_fix` fix the
  same files in place, and `fix_suite` runs several fixes in parallel

By convention lint tests are named `lint_*` and fix targets `fix_*`. Each macro
uses the calling package's `.ruff.toml` or `.rumdl.toml` if it has one, and
otherwise the defaults shipped here in `defaults/` (line length 100; ruff rules
`E`, `F`, `W`, `I`, `B`, `UP`). Pass `config = "..."` to use another file.
`python.bzl` combines everything into a single `python_project` macro.

The linters and Python are the locally installed ones, found on `PATH` when a test
or fix runs. Buck2 runs the fix steps with `buck2 run`, in your environment and
with absolute source paths, so they rewrite the real files. Buck2 does not cache
test results locally, so the tests always run the linters, but with the `PATH` the
buck2 daemon started with: run `buck2 kill` after switching to other versions. The cell
needs no toolchains and uses the prelude bundled with the `buck2` binary. See
`../buck2-import` for a project that consumes this cell.

Usage from another project's `BUCK` file:

```starlark
load(
    "@buck2_lib//:lint.bzl",
    "fix_suite",
    "lint_suite",
    "ruff_fix",
    "ruff_test",
    "rumdl_fix",
    "rumdl_test",
)

ruff_test(name = "lint_ruff")   # all **/*.py
rumdl_test(name = "lint_rumdl") # all **/*.md
lint_suite(name = "lint", tests = [":lint_ruff", ":lint_rumdl"])

ruff_fix(name = "fix_ruff")
rumdl_fix(name = "fix_rumdl")
fix_suite(name = "fix", fixes = [":fix_ruff", ":fix_rumdl"])
```

The following commands lint and fix this cell's own files with its own rules. Make
sure you have `nix` with flakes enabled, or `buck2`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop # Shell with buck2, python3, ruff and rumdl
make test   # buck2 test //...
make fix    # buck2 run :fix
```
