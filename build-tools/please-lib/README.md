# Please Lib

This directory illustrates reusable [Please](https://please.build) build definitions
that other Please repos can import. `build_defs/lint.build_defs` provides lint tests
and fix steps as macros:

- `ruff_test` lints Python files with [ruff](https://docs.astral.sh/ruff/)
- `ruff_format_test` checks that Python files are formatted with `ruff format`
- `rumdl_test` lints Markdown files with [rumdl](https://github.com/rvben/rumdl)
- `ruff_fix` (`ruff check --fix`, then `ruff format`) and `rumdl_fix` fix the
  same files in place, and `fix_suite` runs all fixes in the package in parallel

By convention lint tests are named `lint_*` and fix targets `fix_*`. Lint tests
are labelled `lint`, so `plz test --include lint` runs all of them, and fix
targets are labelled `fix`, which `fix_suite` uses to find them for
`plz run parallel`. Each macro uses the calling package's `.ruff.toml` or
`.rumdl.toml` if it has one, and otherwise the defaults shipped here in
`defaults/` (line length 100; ruff rules `E`, `F`, `W`, `I`, `B`, `UP`). Pass
`config = "..."` to use another file. `build_defs/python.build_defs` combines
everything into a single `python_project` macro.

The fix steps are run with `plz run`, which always runs from the repo root, so
they can write to the source tree. The linters are the locally installed ones,
found on `PATH`. The tests get `PATH` via `pass_env`, which also makes it part of
their hash: with Nix every linter version has its own store path, so a different
version reruns the tests. See `../please-import` for a repo that consumes this
one, and `../bazel-lib` for the same build steps in Bazel.

Usage from another repo's `BUILD` file:

```python
subrepo(name = "please_lib", path = "../please-lib")

subinclude("///please_lib//build_defs:lint")

ruff_test(name = "lint_ruff")   # all **/*.py
rumdl_test(name = "lint_rumdl") # all **/*.md

ruff_fix(name = "fix_ruff")
rumdl_fix(name = "fix_rumdl")
fix_suite(name = "fix")         # plz run //:fix: all fix_* targets, in parallel
```

The following commands lint this repo's own files with its own macros. Make sure
you have `nix` with flakes enabled, or `plz`, `ruff` and `rumdl` on `PATH`. The
flake fetches the Please release pinned in `.plzconfig`, since nixpkgs has none.

```Makefile
nix develop # Shell with plz, python3, ruff and rumdl
make test   # plz test (or plz lint, an alias from .plzconfig)
make fix    # plz run //:fix (or plz fix)
```
