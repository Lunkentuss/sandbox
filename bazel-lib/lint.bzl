"""Lint test macros for use from other Bazel modules.

    load("@sandbox_bazel_lib//:lint.bzl", "ruff_test", "rumdl_test")

    ruff_test(name = "ruff")    # all **/*.py files, config .ruff.toml
    rumdl_test(name = "rumdl")  # all **/*.md files, config .rumdl.toml

By convention, `srcs` defaults to all matching files in the calling package and
below, and `config` to the config file in that package. Both can be overridden.

Each macro creates an sh_test that runs the linter on `srcs` and fails on any
violation. The linter is the one installed locally (see local_tool.bzl); its
binary is a test input, so a different linter version reruns the test.

Labels wrapped in Label() resolve relative to this module, not to the caller,
so callers don't need access to the @local_* repositories.
"""

_LINT_TEST_SH = Label("//:lint_test.sh")
_RUFF = Label("@local_ruff//:ruff")
_RUMDL = Label("@local_rumdl//:rumdl")

def _rootpath(label):
    return "$(rootpath {})".format(label)

def _lint_test(name, linter, linter_args, srcs, config, size = "small", **kwargs):
    native.sh_test(
        name = name,
        srcs = [_LINT_TEST_SH],
        args = [_rootpath(linter)] + linter_args + [_rootpath(config)] + [_rootpath(s) for s in srcs],
        data = [linter, config] + srcs,
        size = size,
        **kwargs
    )

def ruff_test(name, srcs = None, config = ".ruff.toml", args = [], **kwargs):
    """Lints Python files with ruff.

    Args:
      name: Name of the test target.
      srcs: Python files to lint. Defaults to all **/*.py files in the package.
      config: ruff config file (ruff.toml, .ruff.toml or pyproject.toml).
      args: Extra arguments for `ruff check`.
      **kwargs: Passed on to sh_test (e.g. tags, size).
    """
    _lint_test(
        name = name,
        linter = _RUFF,
        linter_args = ["check", "--no-cache"] + args + ["--config"],
        srcs = native.glob(["**/*.py"]) if srcs == None else srcs,
        config = config,
        **kwargs
    )

def rumdl_test(name, srcs = None, config = ".rumdl.toml", args = [], **kwargs):
    """Lints Markdown files with rumdl.

    Args:
      name: Name of the test target.
      srcs: Markdown files to lint. Defaults to all **/*.md files in the package.
      config: rumdl config file (.rumdl.toml).
      args: Extra arguments for `rumdl check`.
      **kwargs: Passed on to sh_test (e.g. tags, size).
    """
    _lint_test(
        name = name,
        linter = _RUMDL,
        linter_args = ["check", "--no-cache"] + args + ["--config"],
        srcs = native.glob(["**/*.md"]) if srcs == None else srcs,
        config = config,
        **kwargs
    )
