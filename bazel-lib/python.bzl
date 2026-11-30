"""A Python project as a single macro: run, smoke test, lint and fix.

    load("@sandbox_bazel_lib//:python.bzl", "python_project")

    python_project(name = "hello", main = "main.py")

assumes this layout in the calling package:

    main.py        entry point (the `main` argument)
    **/*.py        the program's sources, linted with ruff
    **/*.md        documentation, linted with rumdl
    .ruff.toml     ruff config (optional: defaults to bazel-lib's defaults/ruff.toml)
    .rumdl.toml    rumdl config (optional: defaults to bazel-lib's defaults/rumdl.toml)

and creates:

    :hello             bazel run hello              runs main.py with the local python3
    :smoke_test        bazel test smoke_test        runs main.py as a test; fails on a non-zero exit
    :lint_ruff         bazel test lint_ruff         ruff on all Python files
    :lint_ruff_format  bazel test lint_ruff_format  ruff format --check on all Python files
    :lint_rumdl        bazel test lint_rumdl        rumdl on all Markdown files
    :lint              bazel test lint              all lint_* tests, in parallel
    :fix_ruff          bazel run fix_ruff           ruff --fix, then ruff format on all Python files,
                                                    in place (internal steps _fix_ruff_*)
    :fix_rumdl         bazel run fix_rumdl          rumdl --fix on all Markdown files, in place
    :fix               bazel run fix                all fix_* targets, in parallel

Only the program is named after `name`. The others have fixed names, so there is
one python_project per package. `bazel test //...` runs all tests, including the
smoke test.
"""

load(":lint.bzl", "fix_suite", "lint_suite", "ruff_fix", "ruff_format_test", "ruff_test", "rumdl_fix", "rumdl_test")

_PYTHON = Label("@local_python//:python3")
_PYTHON_RUN_SH = Label("//:python_run.sh")

def python_project(
        name,
        main = "main.py",
        srcs = None,
        docs = None,
        ruff_config = None,
        rumdl_config = None,
        **kwargs):
    """Creates run, smoke test, lint and fix targets for a Python project.

    Args:
      name: Name of the program target (for `bazel run`).
      main: Entry point, run as `python3 <main>` from the package root.
      srcs: Python sources. Defaults to all **/*.py files in the package.
      docs: Markdown files. Defaults to all **/*.md files in the package.
      ruff_config: ruff config file. Defaults to the package's .ruff.toml if it
        exists, else bazel-lib's defaults/ruff.toml.
      rumdl_config: rumdl config file. Defaults to the package's .rumdl.toml if it
        exists, else bazel-lib's defaults/rumdl.toml.
      **kwargs: Passed on to every generated target (e.g. tags, visibility).
    """
    if srcs == None:
        srcs = native.glob(["**/*.py"])
    if main not in srcs:
        srcs = srcs + [main]

    # Same command for `bazel run` and the smoke test: python3 -B <main>.
    run = dict(
        srcs = [_PYTHON_RUN_SH],
        args = ["$(rootpath {})".format(_PYTHON), "$(rootpath {})".format(main)],
        data = [_PYTHON] + srcs,
    )

    native.sh_binary(name = name, **(run | kwargs))
    native.sh_test(name = "smoke_test", size = "small", **(run | kwargs))

    ruff_test(name = "lint_ruff", srcs = srcs, config = ruff_config, **kwargs)
    ruff_format_test(name = "lint_ruff_format", srcs = srcs, config = ruff_config, **kwargs)
    rumdl_test(name = "lint_rumdl", srcs = docs, config = rumdl_config, **kwargs)
    lint_suite(name = "lint", **kwargs)

    ruff_fix(name = "fix_ruff", srcs = srcs, config = ruff_config, **kwargs)
    rumdl_fix(name = "fix_rumdl", srcs = docs, config = rumdl_config, **kwargs)
    fix_suite(name = "fix", **kwargs)
