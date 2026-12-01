"""Lint test and fix rules for use from other Buck2 projects.

    load("@buck2_lib//:lint.bzl", "fix_suite", "lint_suite", "ruff_fix", "ruff_format_test",
         "ruff_test", "rumdl_fix", "rumdl_test")

    ruff_test(name = "lint_ruff")                # buck2 test :lint_ruff         lint all **/*.py files
    ruff_format_test(name = "lint_ruff_format")  # buck2 test :lint_ruff_format  check their formatting
    rumdl_test(name = "lint_rumdl")              # buck2 test :lint_rumdl        lint all **/*.md files
    lint_suite(name = "lint", tests = [":lint_ruff", ":lint_ruff_format", ":lint_rumdl"])
                                                 # buck2 test :lint              all of them, in parallel

    ruff_fix(name = "fix_ruff")                  # buck2 run :fix_ruff           fix and format Python in place
    rumdl_fix(name = "fix_rumdl")                # buck2 run :fix_rumdl          fix Markdown in place
    fix_suite(name = "fix", fixes = [":fix_ruff", ":fix_rumdl"])
                                                 # buck2 run :fix                all fixes, in parallel

By convention, `srcs` defaults to all matching files in the calling package and
below. `config` defaults to the package's own config file (.ruff.toml,
.rumdl.toml) if it has one, else to this cell's defaults (defaults/ruff.toml,
defaults/rumdl.toml). Both can be overridden. Name lint tests `lint_*` and fix
targets `fix_*`; lint tests are also labelled "lint" and fix targets "fix", so
`buck2 test //... --include lint` selects all lint tests as well.

The linters are the locally installed ruff and rumdl, found on PATH when the
test or fix runs. Buck2 does not cache test results locally, so `buck2 test`
always runs the linters. Tests get the buck2 daemon's environment, though, which
is fixed when the daemon starts: after switching to a PATH with other linter
versions (e.g. another nix shell), run `buck2 kill`. Fix targets run with the
environment of the `buck2 run` command itself.

Fix targets are `buck2 run` targets: buck2 runs them in your environment and
passes source files as absolute paths, so fixes rewrite the real files.

Labels in rule attribute defaults (the default configs) resolve relative to
this cell, not to the caller, so callers need nothing but the load() above.
"""

LINT_LABEL = "lint"
FIX_LABEL = "fix"

# How to run each linter: check (test) and fix arguments, and which default config.
_LINTERS = {
    "ruff": struct(
        tool = "ruff",
        check_args = ["check", "--no-cache"],
        fix_args = ["check", "--no-cache", "--fix"],
        config = "ruff",
    ),
    "ruff_format": struct(
        tool = "ruff",
        check_args = ["format", "--no-cache", "--check"],
        fix_args = ["format", "--no-cache"],
        config = "ruff",
    ),
    "rumdl": struct(
        tool = "rumdl",
        check_args = ["check", "--no-cache"],
        fix_args = ["check", "--no-cache", "--fix"],
        config = "rumdl",
    ),
}

# Prints the linter's version into the test log, then runs it: <tool> <args...>.
_SHOW_VERSION_AND_RUN = '"$1" --version && exec "$@"'

_LINTER_ATTRS = {
    "args": attrs.list(attrs.string(), default = [], doc = "Extra linter arguments."),
    "config": attrs.option(attrs.source(), default = None, doc = "Config file; defaults below."),
    "kind": attrs.enum(_LINTERS.keys()),
    "labels": attrs.list(attrs.string(), default = []),
    "srcs": attrs.list(attrs.source(), default = []),
    # Resolved in this cell, whichever project uses the rule.
    "_ruff_config": attrs.source(default = "//defaults:ruff"),
    "_rumdl_config": attrs.source(default = "//defaults:rumdl"),
}

def _linter_command(ctx, fix):
    linter = _LINTERS[ctx.attrs.kind]
    config = ctx.attrs.config or getattr(ctx.attrs, "_" + linter.config + "_config")
    return cmd_args(
        linter.tool,
        linter.fix_args if fix else linter.check_args,
        ctx.attrs.args,
        "--config",
        config,
        ctx.attrs.srcs,
    )

def _linter_test_impl(ctx):
    command = cmd_args("bash", "-c", _SHOW_VERSION_AND_RUN, "lint", _linter_command(ctx, fix = False))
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

_linter_test = rule(impl = _linter_test_impl, attrs = _LINTER_ATTRS)

def _linter_fix_impl(ctx):
    return [DefaultInfo(), RunInfo(args = _linter_command(ctx, fix = True))]

_linter_fix = rule(impl = _linter_fix_impl, attrs = _LINTER_ATTRS)

def _run_commands_impl(ctx):
    """A script that runs the commands' RunInfo, in parallel or one after the other.

    Every command runs even if another fails; the script fails if any did. In
    parallel mode each command's output is printed as one block when it is done.
    """
    script = ctx.actions.declare_output(ctx.label.name + ".sh")
    lines = [
        "#!/usr/bin/env bash",
        "# Generated by buck2-lib's lint.bzl for {}".format(ctx.label.raw_target()),
        "set -u",
        # Paths below are relative to this script's directory.
        'cd "$(dirname "$0")"',
        "status=0",
    ]
    if ctx.attrs.parallel:
        lines.append('logs="$(mktemp -d)"; trap \'rm -rf "$logs"\' EXIT')
    for i, command in enumerate(ctx.attrs.commands):
        cmd = cmd_args(command[RunInfo], quote = "shell", relative_to = (script, 1))
        if ctx.attrs.parallel:
            lines.append(cmd_args("(", cmd, ') >"$logs/{i}" 2>&1 & pid{i}=$!'.format(i = i), delimiter = " "))
        else:
            lines.append(cmd_args(cmd, "|| status=1", delimiter = " "))
    if ctx.attrs.parallel:
        for i in range(len(ctx.attrs.commands)):
            lines.append('wait "$pid{i}" || status=1; cat "$logs/{i}"'.format(i = i))
    lines.append('exit "$status"')
    ctx.actions.write(script, lines, is_executable = True, allow_args = True)
    return [
        DefaultInfo(default_output = script),
        RunInfo(args = cmd_args(script, hidden = [c[RunInfo] for c in ctx.attrs.commands])),
    ]

run_commands = rule(
    impl = _run_commands_impl,
    attrs = {
        "commands": attrs.list(attrs.dep(providers = [RunInfo]), doc = "Targets to run."),
        "labels": attrs.list(attrs.string(), default = []),
        "parallel": attrs.bool(default = True, doc = "False: one after the other."),
    },
    doc = "Runs several `buck2 run` targets from one, in parallel or in order.",
)

def _suite_impl(_ctx):
    return [DefaultInfo()]

_suite = rule(impl = _suite_impl, attrs = {})

def _python_srcs(srcs):
    return native.glob(["**/*.py"]) if srcs == None else srcs

def _markdown_srcs(srcs):
    return native.glob(["**/*.md"]) if srcs == None else srcs

def _config(config, local_file):
    """The given config, else the calling package's local_file if it exists, else None.

    None makes the rule use this cell's default config.
    """
    if config != None:
        return config
    if native.glob([local_file]):
        return local_file
    return None

def _lint_test(name, kind, srcs, config, args, labels, **kwargs):
    _linter_test(
        name = name,
        kind = kind,
        srcs = srcs,
        config = config,
        args = args,
        labels = labels + [LINT_LABEL],
        **kwargs
    )

def ruff_test(name, srcs = None, config = None, args = [], labels = [], **kwargs):
    """Lints Python files with `ruff check`.

    Args:
      name: Name of the test target, by convention lint_*.
      srcs: Python files. Defaults to all **/*.py files in the package.
      config: ruff config file. Defaults to the package's .ruff.toml if it exists,
        else defaults/ruff.toml of this cell.
      args: Extra arguments for `ruff check`.
      labels: Extra labels; "lint" is always added.
      **kwargs: Passed on to the rule (e.g. visibility).
    """
    _lint_test(name, "ruff", _python_srcs(srcs), _config(config, ".ruff.toml"), args, labels, **kwargs)

def ruff_format_test(name, srcs = None, config = None, args = [], labels = [], **kwargs):
    """Checks that Python files are formatted with `ruff format`. Args as for ruff_test."""
    _lint_test(name, "ruff_format", _python_srcs(srcs), _config(config, ".ruff.toml"), args, labels, **kwargs)

def rumdl_test(name, srcs = None, config = None, args = [], labels = [], **kwargs):
    """Lints Markdown files with `rumdl check`.

    Args:
      name: Name of the test target, by convention lint_*.
      srcs: Markdown files. Defaults to all **/*.md files in the package.
      config: rumdl config file. Defaults to the package's .rumdl.toml if it exists,
        else defaults/rumdl.toml of this cell.
      args: Extra arguments for `rumdl check`.
      labels: Extra labels; "lint" is always added.
      **kwargs: Passed on to the rule (e.g. visibility).
    """
    _lint_test(name, "rumdl", _markdown_srcs(srcs), _config(config, ".rumdl.toml"), args, labels, **kwargs)

def lint_suite(name, tests, **kwargs):
    """A target whose `buck2 test` runs all the given lint tests, in parallel.

    Uses Buck2's built-in `tests` attribute, which `buck2 test` follows.

    Args:
      name: Name of the target, by convention "lint".
      tests: The lint tests, e.g. [":lint_ruff", ":lint_rumdl"].
      **kwargs: Passed on to the rule (e.g. visibility).
    """
    _suite(name = name, tests = tests, **kwargs)

def ruff_fix(name, srcs = None, config = None, args = [], **kwargs):
    """Fixes and formats Python files in place (use with buck2 run).

    Runs `ruff check --fix` (internal target `_<name>_check`), then `ruff format`
    (`_<name>_format`), one after the other, since both rewrite the same files.

    Args:
      name: Name of the target, by convention fix_*.
      srcs: Python files. Defaults to all **/*.py files in the package.
      config: ruff config file. Defaults as for ruff_test.
      args: Extra arguments for `ruff check --fix`.
      **kwargs: Passed on to the generated targets.
    """
    srcs = _python_srcs(srcs)
    config = _config(config, ".ruff.toml")
    check = "_" + name + "_check"
    format = "_" + name + "_format"
    _linter_fix(name = check, kind = "ruff", srcs = srcs, config = config, args = args, **kwargs)
    _linter_fix(name = format, kind = "ruff_format", srcs = srcs, config = config, **kwargs)
    run_commands(
        name = name,
        commands = [":" + check, ":" + format],
        parallel = False,
        labels = [FIX_LABEL],
        **kwargs
    )

def rumdl_fix(name, srcs = None, config = None, args = [], **kwargs):
    """Fixes Markdown files in place with `rumdl check --fix` (use with buck2 run).

    Args:
      name: Name of the target, by convention fix_*.
      srcs: Markdown files. Defaults to all **/*.md files in the package.
      config: rumdl config file. Defaults as for rumdl_test.
      args: Extra arguments for `rumdl check --fix`.
      **kwargs: Passed on to the rule.
    """
    _linter_fix(
        name = name,
        kind = "rumdl",
        srcs = _markdown_srcs(srcs),
        config = _config(config, ".rumdl.toml"),
        args = args,
        labels = [FIX_LABEL],
        **kwargs
    )

def fix_suite(name, fixes, **kwargs):
    """Runs the given fix targets in parallel (use with buck2 run).

    Only combine fixes that rewrite different files (e.g. Python and Markdown);
    fixes for the same files belong in one sequential target, like ruff_fix.

    Args:
      name: Name of the target, by convention "fix".
      fixes: Fix targets, e.g. [":fix_ruff", ":fix_rumdl"].
      **kwargs: Passed on to the rule.
    """
    run_commands(name = name, commands = fixes, parallel = True, **kwargs)
