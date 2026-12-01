# Please Import

This directory illustrates a [Please](https://please.build) repo that imports
build definitions from another repo, `../please-lib`, and uses them on its own
files. `BUILD` contains a single `python_project` call, which assumes a standard
layout (`main.py`, `**/*.py`, `**/*.md`) and creates these targets:

| Target                | Command                         | What it does                          |
| --------------------- | ------------------------------- | ------------------------------------- |
| `//:hello`            | `plz run //:hello`              | Runs `main.py`                        |
| `//:smoke_test`       | `plz test //:smoke_test`        | Runs `main.py` as a test              |
| `//:lint_ruff`        | `plz test //:lint_ruff`         | Lints Python files with ruff          |
| `//:lint_ruff_format` | `plz test //:lint_ruff_format`  | Checks Python formatting              |
| `//:lint_rumdl`       | `plz test //:lint_rumdl`        | Lints Markdown files with rumdl       |
|                       | `plz lint`                      | Runs all `lint_*` tests, in parallel  |
| `//:fix_ruff`         | `plz run //:fix_ruff`           | Fixes and formats Python in place     |
| `//:fix_rumdl`        | `plz run //:fix_rumdl`          | Fixes Markdown in place               |
| `//:fix`              | `plz run //:fix` (or `plz fix`) | Runs all `fix_*` targets, in parallel |

Please has no test suite rule: the lint tests are labelled `lint`, and `plz lint`
is an alias in `.plzconfig` for `plz test --include lint`.

This repo has no `.ruff.toml` or `.rumdl.toml`, so the linters use the default
configs shipped with `please-lib`. Adding either file here overrides the default.

`plz test` runs all tests, including the smoke test. The fix steps write to the
source files, so they are `plz run` targets rather than tests.

`BUILD` declares `please-lib` as the subrepo `please_lib` with a path to the
sibling directory, and subincludes its build definitions from there. A repo
elsewhere would use the commented-out `github_repo` instead, which fetches
`please-lib` from GitHub. The dev shell comes from the `please-lib` flake.

The following commands can be used to illustrate its usage. Make sure you have
`nix` with flakes enabled, or `plz`, `python3`, `ruff` and `rumdl` on `PATH`.

```Makefile
nix develop        # Shell with plz, python3, ruff and rumdl (from please-lib)
make test          # All tests: smoke test and lint (plz test)
make lint          # All lint tests (plz lint)
make fix           # All fixes, in place (plz fix)
make run           # Run the program (plz run //:hello)
```
