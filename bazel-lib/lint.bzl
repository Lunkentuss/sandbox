"""Lint test and fix macros for use from other Bazel modules.

    load("@sandbox_bazel_lib//:lint.bzl", "lint_fix", "ruff_fix", "ruff_format_test", "ruff_test", "rumdl_fix", "rumdl_test")

    ruff_test(name = "ruff")                # bazel test ruff:         lint all **/*.py files
    ruff_format_test(name = "ruff_format")  # bazel test ruff_format:  check their formatting
    rumdl_test(name = "rumdl")              # bazel test rumdl:        lint all **/*.md files
    ruff_fix(name = "ruff_fix")             # bazel run ruff_fix:      fix and format Python in place
    rumdl_fix(name = "rumdl_fix")           # bazel run rumdl_fix:     fix Markdown in place
    lint_fix(name = "fix", fixes = [":ruff_fix", ":rumdl_fix"])
                                            # bazel run fix:           both fixes, in parallel

By convention, `srcs` defaults to all matching files in the calling package and
below, and `config` to the config file in that package (.ruff.toml, .rumdl.toml).
Both can be overridden.

The *_test macros create an sh_test that runs the linter on `srcs` and fails on
any violation. The *_fix macros create targets for `bazel run` that run the same
linter, files and config in fix mode in the source tree, so fixes land in the
real files. ruff_fix covers both tests' issues: `ruff check --fix` for lint
violations, then `ruff format` for formatting, one after the other (they rewrite
the same files). lint_fix runs fix targets in parallel. The sequencing and
parallelism come from `multirun` (rules_multirun). The linter is the one
installed locally (see local_tool.bzl); its binary is a test input, so a
different linter version reruns the test.

Labels wrapped in Label() resolve relative to this module, not to the caller,
so callers don't need access to the @local_* repositories.
"""

load("@rules_multirun//:defs.bzl", "multirun")

_LINT_TEST_SH = Label("//:lint_test.sh")
_FIX_SH = Label("//:fix.sh")
_RUFF = Label("@local_ruff//:ruff")
_RUMDL = Label("@local_rumdl//:rumdl")

def _rootpath(label):
    return "$(rootpath {})".format(label)

# A linter invocation: `<linter> <check or fix args...> --config <config> <srcs...>`.
# Shared by the test (check_args) and the fix target (fix_args), so both see the
# same files and config.

def _python_srcs(srcs):
    return native.glob(["**/*.py"]) if srcs == None else srcs

def _ruff(srcs, config, args):
    return struct(
        linter = _RUFF,
        check_args = ["check", "--no-cache"] + args,
        fix_args = ["check", "--no-cache", "--fix"] + args,
        srcs = _python_srcs(srcs),
        config = config,
    )

def _ruff_format(srcs, config, args):
    return struct(
        linter = _RUFF,
        check_args = ["format", "--no-cache", "--check"] + args,
        fix_args = ["format", "--no-cache"] + args,
        srcs = _python_srcs(srcs),
        config = config,
    )

def _rumdl(srcs, config, args):
    return struct(
        linter = _RUMDL,
        check_args = ["check", "--no-cache"] + args,
        fix_args = ["check", "--no-cache", "--fix"] + args,
        srcs = native.glob(["**/*.md"]) if srcs == None else srcs,
        config = config,
    )

def _command_args(cmd, mode_args):
    return ([_rootpath(cmd.linter)] + mode_args +
            ["--config", _rootpath(cmd.config)] +
            [_rootpath(s) for s in cmd.srcs])

def _command_data(cmd):
    return [cmd.linter, cmd.config] + cmd.srcs

def _lint_test(name, cmd, size = "small", **kwargs):
    native.sh_test(
        name = name,
        srcs = [_LINT_TEST_SH],
        args = _command_args(cmd, cmd.check_args),
        data = _command_data(cmd),
        size = size,
        **kwargs
    )

def _fix_binary(name, cmd, **kwargs):
    """An sh_binary for `bazel run` that runs one linter command in fix mode."""
    native.sh_binary(
        name = name,
        srcs = [_FIX_SH],
        args = _command_args(cmd, cmd.fix_args),
        data = _command_data(cmd),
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
    _lint_test(name = name, cmd = _ruff(srcs, config, args), **kwargs)

def ruff_format_test(name, srcs = None, config = ".ruff.toml", args = [], **kwargs):
    """Checks that Python files are formatted with `ruff format`.

    Args:
      name: Name of the test target.
      srcs: Python files to check. Defaults to all **/*.py files in the package.
      config: ruff config file (ruff.toml, .ruff.toml or pyproject.toml).
      args: Extra arguments for `ruff format --check`.
      **kwargs: Passed on to sh_test (e.g. tags, size).
    """
    _lint_test(name = name, cmd = _ruff_format(srcs, config, args), **kwargs)

def rumdl_test(name, srcs = None, config = ".rumdl.toml", args = [], **kwargs):
    """Lints Markdown files with rumdl.

    Args:
      name: Name of the test target.
      srcs: Markdown files to lint. Defaults to all **/*.md files in the package.
      config: rumdl config file (.rumdl.toml).
      args: Extra arguments for `rumdl check`.
      **kwargs: Passed on to sh_test (e.g. tags, size).
    """
    _lint_test(name = name, cmd = _rumdl(srcs, config, args), **kwargs)

def ruff_fix(name, srcs = None, config = ".ruff.toml", args = [], **kwargs):
    """Fixes and formats Python files in place (use with bazel run).

    Runs `ruff check --fix` (target `<name>_check`), then `ruff format`
    (`<name>_format`), which together fix what ruff_test and ruff_format_test
    report (where ruff can fix it). They run one after the other, since both
    rewrite the same files.

    Args:
      name: Name of the target.
      srcs: Python files to fix. Defaults to all **/*.py files in the package.
      config: ruff config file.
      args: Extra arguments for `ruff check --fix`.
      **kwargs: Passed on to sh_binary.
    """
    _fix_binary(name = name + "_check", cmd = _ruff(srcs, config, args), **kwargs)
    _fix_binary(name = name + "_format", cmd = _ruff_format(srcs, config, []), **kwargs)
    multirun(
        name = name,
        commands = [":" + name + "_check", ":" + name + "_format"],
        jobs = 1,  # in order
        keep_going = True,  # format even if check left unfixable issues
        **kwargs
    )

def rumdl_fix(name, srcs = None, config = ".rumdl.toml", args = [], **kwargs):
    """Fixes Markdown files in place with `rumdl check --fix` (use with bazel run).

    Args:
      name: Name of the target.
      srcs: Markdown files to fix. Defaults to all **/*.md files in the package.
      config: rumdl config file.
      args: Extra arguments for `rumdl check --fix`.
      **kwargs: Passed on to sh_binary.
    """
    _fix_binary(name = name, cmd = _rumdl(srcs, config, args), **kwargs)

def lint_fix(name, fixes, **kwargs):
    """Runs several fix targets in parallel from a single target (use with bazel run).

    Example: lint_fix(name = "fix", fixes = [":ruff_fix", ":rumdl_fix"])

    Only combine fixes that rewrite different files (e.g. Python and Markdown);
    fixes for the same files belong in one sequential target, like ruff_fix.

    Args:
      name: Name of the target.
      fixes: Fix targets to run, e.g. from ruff_fix and rumdl_fix.
      **kwargs: Passed on to multirun.
    """
    multirun(
        name = name,
        commands = fixes,
        jobs = 0,  # all in parallel
        buffer_output = True,  # print each fix's output as one block
        **kwargs
    )
