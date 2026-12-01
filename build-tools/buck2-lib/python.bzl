"""A Python project as a single macro: run, smoke test, lint and fix.

    load("@buck2_lib//:python.bzl", "python_project")

    python_project(name = "hello", main = "main.py")

assumes this layout in the calling package:

    main.py        entry point (the `main` argument)
    **/*.py        the program's sources, linted with ruff
    **/*.md        documentation, linted with rumdl
    .ruff.toml     ruff config (optional: defaults to buck2-lib's defaults/ruff.toml)
    .rumdl.toml    rumdl config (optional: defaults to buck2-lib's defaults/rumdl.toml)

and creates:

    :hello             buck2 run :hello              runs main.py with the local python3
    :smoke_test        buck2 test :smoke_test        runs main.py as a test; fails on a non-zero exit
    :lint_ruff         buck2 test :lint_ruff         ruff on all Python files
    :lint_ruff_format  buck2 test :lint_ruff_format  ruff format --check on all Python files
    :lint_rumdl        buck2 test :lint_rumdl        rumdl on all Markdown files
    :lint              buck2 test :lint              all lint_* tests, in parallel
    :fix_ruff          buck2 run :fix_ruff           ruff --fix, then ruff format on all Python files,
                                                     in place (internal steps _fix_ruff_*)
    :fix_rumdl         buck2 run :fix_rumdl          rumdl --fix on all Markdown files, in place
    :fix               buck2 run :fix                all fix_* targets, in parallel

Only the program is named after `name`. The others have fixed names, so there is
one python_project per package. `buck2 test //...` runs all tests, including the
smoke test.
"""

load(":lint.bzl", "fix_suite", "lint_suite", "ruff_fix", "ruff_format_test", "ruff_test", "rumdl_fix", "rumdl_test")

def _python_command(ctx):
    # The local python3 from PATH; -B: no __pycache__ next to the sources.
    return cmd_args("python3", "-B", ctx.attrs.main, hidden = ctx.attrs.srcs)

def _python_binary_impl(ctx):
    return [DefaultInfo(), RunInfo(args = _python_command(ctx))]

_python_binary = rule(
    impl = _python_binary_impl,
    attrs = {
        "main": attrs.source(),
        "srcs": attrs.list(attrs.source(), default = []),
    },
)

def _python_smoke_test_impl(ctx):
    command = _python_command(ctx)
    return [
        DefaultInfo(),
        RunInfo(args = command),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [command],
            labels = ctx.attrs.labels,
            run_from_project_root = True,
            use_project_relative_paths = True,
        ),
    ]

_python_smoke_test = rule(
    impl = _python_smoke_test_impl,
    attrs = {
        "labels": attrs.list(attrs.string(), default = []),
        "main": attrs.source(),
        "srcs": attrs.list(attrs.source(), default = []),
    },
)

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
      name: Name of the program target (for `buck2 run`).
      main: Entry point, run as `python3 <main>`.
      srcs: Python sources. Defaults to all **/*.py files in the package.
      docs: Markdown files. Defaults to all **/*.md files in the package.
      ruff_config: ruff config file. Defaults to the package's .ruff.toml if it
        exists, else buck2-lib's defaults/ruff.toml.
      rumdl_config: rumdl config file. Defaults to the package's .rumdl.toml if it
        exists, else buck2-lib's defaults/rumdl.toml.
      **kwargs: Passed on to every generated target (e.g. visibility).
    """
    if srcs == None:
        srcs = native.glob(["**/*.py"])
    if main not in srcs:
        srcs = srcs + [main]

    _python_binary(name = name, main = main, srcs = srcs, **kwargs)
    _python_smoke_test(name = "smoke_test", main = main, srcs = srcs, **kwargs)

    ruff_test(name = "lint_ruff", srcs = srcs, config = ruff_config, **kwargs)
    ruff_format_test(name = "lint_ruff_format", srcs = srcs, config = ruff_config, **kwargs)
    rumdl_test(name = "lint_rumdl", srcs = docs, config = rumdl_config, **kwargs)
    lint_suite(name = "lint", tests = [":lint_ruff", ":lint_ruff_format", ":lint_rumdl"], **kwargs)

    ruff_fix(name = "fix_ruff", srcs = srcs, config = ruff_config, **kwargs)
    rumdl_fix(name = "fix_rumdl", srcs = docs, config = rumdl_config, **kwargs)
    fix_suite(name = "fix", fixes = [":fix_ruff", ":fix_rumdl"], **kwargs)
