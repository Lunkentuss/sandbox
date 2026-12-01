"""Lint test and fix macros for use from other Bazel modules.

    load("@sandbox_bazel_lib//:lint.bzl", "fix_suite", "lint_suite", "ruff_fix", "ruff_format_test", "ruff_test", "rumdl_fix", "rumdl_test")

    ruff_test(name = "lint_ruff")                # bazel test lint_ruff:         lint all **/*.py files
    ruff_format_test(name = "lint_ruff_format")  # bazel test lint_ruff_format:  check their formatting
    rumdl_test(name = "lint_rumdl")              # bazel test lint_rumdl:        lint all **/*.md files
    lint_suite(name = "lint")                    # bazel test lint:              all lint tests, in parallel

    ruff_fix(name = "fix_ruff")                  # bazel run fix_ruff:           fix and format Python in place
    rumdl_fix(name = "fix_rumdl")                # bazel run fix_rumdl:          fix Markdown in place
    fix_suite(name = "fix")                      # bazel run fix:                all fixes, in parallel

By convention, `srcs` defaults to all matching files in the calling package and
below. `config` defaults to the package's own config file (.ruff.toml,
.rumdl.toml) if it has one, else to this module's defaults (defaults/ruff.toml,
defaults/rumdl.toml). Both can be overridden. Name lint tests `lint_*` and fix
targets `fix_*`.

The *_test macros create an sh_test that runs the linter on `srcs` and fails on
any violation, tagged "lint". lint_suite is a test_suite of every test in the
package tagged "lint"; Bazel runs them in parallel.

The *_fix macros create targets for `bazel run` that run the same linter, files
and config in fix mode in the source tree, so fixes land in the real files. They
are tagged "fix", and fix_suite runs every target in the package tagged "fix" in
parallel. ruff_fix covers both ruff tests: `ruff check --fix`, then `ruff format`,
one after the other in internal `_<name>_*` steps (they rewrite the same files).
The sequencing and parallelism come from `multirun` (rules_multirun).

The linter is the one installed locally (see local_tool.bzl); its binary is a
test input, so a different linter version reruns the test. Labels wrapped in
Label() resolve relative to this module, not to the caller, so callers don't
need access to the @local_* repositories.
"""

load("@rules_multirun//:defs.bzl", "multirun")

_LINT_TEST_SH = Label("//:lint_test.sh")
_FIX_SH = Label("//:fix.sh")
_RUFF = Label("@local_ruff//:ruff")
_RUMDL = Label("@local_rumdl//:rumdl")
_DEFAULT_RUFF_CONFIG = Label("//:defaults/ruff.toml")
_DEFAULT_RUMDL_CONFIG = Label("//:defaults/rumdl.toml")

# Tags that lint_suite and fix_suite collect targets by.
LINT_TAG = "lint"
FIX_TAG = "fix"

def _rootpath(label):
    return "$(rootpath {})".format(label)

def _with_tag(kwargs, tag):
    """Returns kwargs with `tag` added to its tags."""
    return kwargs | {"tags": kwargs.get("tags", []) + [tag]}

# A linter invocation: `<linter> <check or fix args...> --config <config> <srcs...>`.
# Shared by the test (check_args) and the fix target (fix_args), so both see the
# same files and config.

def _python_srcs(srcs):
    return native.glob(["**/*.py"]) if srcs == None else srcs

def _config(config, local_file, default):
    """The given config, else the calling package's local_file if it exists, else default."""
    if config != None:
        return config
    if native.glob([local_file], allow_empty = True):
        return local_file
    return default

def _ruff_config(config):
    return _config(config, ".ruff.toml", _DEFAULT_RUFF_CONFIG)

def _rumdl_config(config):
    return _config(config, ".rumdl.toml", _DEFAULT_RUMDL_CONFIG)

def _ruff(srcs, config, args):
    return struct(
        linter = _RUFF,
        check_args = ["check", "--no-cache"] + args,
        fix_args = ["check", "--no-cache", "--fix"] + args,
        srcs = _python_srcs(srcs),
        config = _ruff_config(config),
    )

def _ruff_format(srcs, config, args):
    return struct(
        linter = _RUFF,
        check_args = ["format", "--no-cache", "--check"] + args,
        fix_args = ["format", "--no-cache"] + args,
        srcs = _python_srcs(srcs),
        config = _ruff_config(config),
    )

def _rumdl(srcs, config, args):
    return struct(
        linter = _RUMDL,
        check_args = ["check", "--no-cache"] + args,
        fix_args = ["check", "--no-cache", "--fix"] + args,
        srcs = native.glob(["**/*.md"]) if srcs == None else srcs,
        config = _rumdl_config(config),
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
        **_with_tag(kwargs, LINT_TAG)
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

def ruff_test(name, srcs = None, config = None, args = [], **kwargs):
    """Lints Python files with ruff.

    Args:
      name: Name of the test target, by convention lint_*.
      srcs: Python files to lint. Defaults to all **/*.py files in the package.
      config: ruff config file. Defaults to the package's .ruff.toml if it exists,
        else defaults/ruff.toml of this module.
      args: Extra arguments for `ruff check`.
      **kwargs: Passed on to sh_test (e.g. tags, size).
    """
    _lint_test(name = name, cmd = _ruff(srcs, config, args), **kwargs)

def ruff_format_test(name, srcs = None, config = None, args = [], **kwargs):
    """Checks that Python files are formatted with `ruff format`.

    Args:
      name: Name of the test target, by convention lint_*.
      srcs: Python files to check. Defaults to all **/*.py files in the package.
      config: ruff config file. Defaults to the package's .ruff.toml if it exists,
        else defaults/ruff.toml of this module.
      args: Extra arguments for `ruff format --check`.
      **kwargs: Passed on to sh_test (e.g. tags, size).
    """
    _lint_test(name = name, cmd = _ruff_format(srcs, config, args), **kwargs)

def rumdl_test(name, srcs = None, config = None, args = [], **kwargs):
    """Lints Markdown files with rumdl.

    Args:
      name: Name of the test target, by convention lint_*.
      srcs: Markdown files to lint. Defaults to all **/*.md files in the package.
      config: rumdl config file. Defaults to the package's .rumdl.toml if it exists,
        else defaults/rumdl.toml of this module.
      args: Extra arguments for `rumdl check`.
      **kwargs: Passed on to sh_test (e.g. tags, size).
    """
    _lint_test(name = name, cmd = _rumdl(srcs, config, args), **kwargs)

def lint_suite(name, **kwargs):
    """A test suite of all lint tests in the package (use with bazel test).

    Includes every test in the package tagged "lint", which the *_test macros
    above add, wherever in the BUILD file they are declared. Bazel runs the
    tests in parallel.

    Args:
      name: Name of the suite, by convention "lint".
      **kwargs: Passed on to test_suite.
    """
    native.test_suite(name = name, tags = [LINT_TAG], **kwargs)

def ruff_fix(name, srcs = None, config = None, args = [], **kwargs):
    """Fixes and formats Python files in place (use with bazel run).

    Runs `ruff check --fix` (internal step `_<name>_check`), then `ruff format`
    (`_<name>_format`), which together fix what ruff_test and ruff_format_test
    report (where ruff can fix it). They run one after the other, since both
    rewrite the same files.

    Args:
      name: Name of the target, by convention fix_*.
      srcs: Python files to fix. Defaults to all **/*.py files in the package.
      config: ruff config file. Defaults as for ruff_test.
      args: Extra arguments for `ruff check --fix`.
      **kwargs: Passed on to the generated targets.
    """
    check = "_" + name + "_check"
    format = "_" + name + "_format"
    _fix_binary(name = check, cmd = _ruff(srcs, config, args), **kwargs)
    _fix_binary(name = format, cmd = _ruff_format(srcs, config, []), **kwargs)
    multirun(
        name = name,
        commands = [":" + check, ":" + format],
        jobs = 1,  # in order
        keep_going = True,  # format even if check left unfixable issues
        **_with_tag(kwargs, FIX_TAG)
    )

def rumdl_fix(name, srcs = None, config = None, args = [], **kwargs):
    """Fixes Markdown files in place with `rumdl check --fix` (use with bazel run).

    Args:
      name: Name of the target, by convention fix_*.
      srcs: Markdown files to fix. Defaults to all **/*.md files in the package.
      config: rumdl config file. Defaults as for rumdl_test.
      args: Extra arguments for `rumdl check --fix`.
      **kwargs: Passed on to sh_binary.
    """
    _fix_binary(name = name, cmd = _rumdl(srcs, config, args), **_with_tag(kwargs, FIX_TAG))

def fix_suite(name, fixes = None, **kwargs):
    """Runs all fix targets in the package in parallel (use with bazel run).

    Only combine fixes that rewrite different files (e.g. Python and Markdown);
    fixes for the same files belong in one sequential target, like ruff_fix.

    Args:
      name: Name of the target, by convention "fix".
      fixes: Fix targets to run. Defaults to every target tagged "fix" that is
        declared in the package before this call (from ruff_fix, rumdl_fix).
      **kwargs: Passed on to multirun.
    """
    if fixes == None:
        fixes = sorted([
            ":" + rule["name"]
            for rule in native.existing_rules().values()
            if FIX_TAG in rule.get("tags", [])
        ])
    multirun(
        name = name,
        commands = fixes,
        jobs = 0,  # all in parallel
        buffer_output = True,  # print each fix's output as one block
        **kwargs
    )
