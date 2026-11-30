"""A Python project as a single macro: run, smoke test and lint.

    load("@sandbox_bazel_lib//:python.bzl", "python_project")

    python_project(name = "hello", main = "main.py")

assumes this layout in the calling package:

    main.py        entry point (the `main` argument)
    **/*.py        the program's sources, linted with ruff
    **/*.md        documentation, linted with rumdl
    .ruff.toml     ruff config
    .rumdl.toml    rumdl config

and creates:

    :hello             bazel run  //:hello       runs main.py with the local python3
    :hello_smoke_test  runs main.py as a test; fails on a non-zero exit
    :hello_ruff        ruff on all Python files
    :hello_rumdl       rumdl on all Markdown files
    :hello_test        bazel test //:hello_test  all three tests above
"""

load(":lint.bzl", "ruff_test", "rumdl_test")

_PYTHON = Label("@local_python//:python3")
_PYTHON_RUN_SH = Label("//:python_run.sh")

def python_project(
        name,
        main = "main.py",
        srcs = None,
        docs = None,
        ruff_config = ".ruff.toml",
        rumdl_config = ".rumdl.toml",
        **kwargs):
    """Creates run, smoke test and lint targets for a Python project.

    Args:
      name: Base name for the generated targets.
      main: Entry point, run as `python3 <main>` from the package root.
      srcs: Python sources. Defaults to all **/*.py files in the package.
      docs: Markdown files. Defaults to all **/*.md files in the package.
      ruff_config: ruff config file.
      rumdl_config: rumdl config file.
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
    native.sh_test(name = name + "_smoke_test", size = "small", **(run | kwargs))

    ruff_test(name = name + "_ruff", srcs = srcs, config = ruff_config, **kwargs)
    rumdl_test(name = name + "_rumdl", srcs = docs, config = rumdl_config, **kwargs)

    native.test_suite(
        name = name + "_test",
        tests = [
            name + "_smoke_test",
            name + "_ruff",
            name + "_rumdl",
        ],
        **kwargs
    )
