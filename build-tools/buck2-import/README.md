# Buck2 Import

This directory illustrates a [Buck2](https://buck2.build) project that imports
build steps from another cell, `../buck2-lib`, and uses them on its own files.
`BUCK` contains a single `python_project` call, which assumes a standard layout
(`main.py`, `**/*.py`, `**/*.md`) and creates these targets:

| Target                | Command                        | What it does                          |
| --------------------- | ------------------------------ | ------------------------------------- |
| `//:hello`            | `buck2 run :hello`             | Runs `main.py`                        |
| `//:smoke_test`       | `buck2 test :smoke_test`       | Runs `main.py` as a test              |
| `//:lint_ruff`        | `buck2 test :lint_ruff`        | Lints Python files with ruff          |
| `//:lint_ruff_format` | `buck2 test :lint_ruff_format` | Checks Python formatting              |
| `//:lint_rumdl`       | `buck2 test :lint_rumdl`       | Lints Markdown files with rumdl       |
| `//:lint`             | `buck2 test :lint`             | Runs all `lint_*` tests, in parallel  |
| `//:fix_ruff`         | `buck2 run :fix_ruff`          | Fixes and formats Python in place     |
| `//:fix_rumdl`        | `buck2 run :fix_rumdl`         | Fixes Markdown in place               |
| `//:fix`              | `buck2 run :fix`               | Runs all `fix_*` targets, in parallel |

This project has no `.ruff.toml` or `.rumdl.toml`, so the linters use the default
configs shipped with `buck2-lib`. Adding either file here overrides the default.

`buck2 test //...` runs all tests, including the smoke test. The fix steps write
to the source files, so they are `buck2 run` targets rather than tests.

`.buckconfig` makes `buck2-lib` the cell `buck2_lib`. Buck2 only accepts cells
inside the project, so `third_party/buck2_lib` is a symlink to `../buck2-lib`,
created by `make` and by `nix develop` (it is not committed). A project in another
repository would add the sandbox repository as a git submodule instead and point
the cell at its `build-tools/buck2-lib` subdirectory, see the comment in
`.buckconfig`. The
dev shell comes from the `buck2-lib` flake.

The following commands can be used to illustrate its usage. Make sure you have
`nix` with flakes enabled, or `buck2`, `python3`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop # Shell with buck2, python3, ruff and rumdl (from buck2-lib)
make test   # All tests: smoke test and lint (buck2 test //...)
make lint   # All lint tests (buck2 test :lint)
make fix    # All fixes, in place (buck2 run :fix)
make run    # Run the program (buck2 run :hello)
```
