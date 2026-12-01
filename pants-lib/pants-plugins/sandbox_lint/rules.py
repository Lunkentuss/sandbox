"""Lint and fix rules for ruff and rumdl, using the binaries installed locally.

Tools, by Pants tool id (`pants lint --only=<id>`, `[<id>].skip`):

    ruff-check   lint: ruff check            fix: ruff check --fix
    ruff-format  lint: ruff format --check   fix: ruff format
    rumdl        lint: rumdl check           fix: rumdl check --fix

They work on files, not targets: every *.py or *.md file matched by the command-line
specs (e.g. `::`) is processed, without BUILD targets for it.

Pants itself handles the parallelism. `pants lint` runs all three linters at the same
time. `pants fix` runs fixers before formatters and chains the tools that work on the
same files, so `ruff check --fix` runs before `ruff format` on the Python files, while
rumdl works on the Markdown files in parallel.

The binaries are found on [system-binaries].system_binary_paths (set it to ["<PATH>"]).
Their `--version` output is a fingerprint that is part of each process's cache key, so
a different version reruns the tools instead of reusing cached results.

The config is the build root's .ruff.toml / .rumdl.toml if it exists, else the default
shipped in pants-lib's defaults/ directory.
"""

from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path

from pants.core.goals.fix import FixFilesRequest, FixResult
from pants.core.goals.fmt import FmtFilesRequest, FmtResult
from pants.core.goals.lint import LintFilesRequest, LintResult
from pants.core.util_rules.partitions import PartitionerType, Partitions
from pants.core.util_rules.system_binaries import (
    BinaryPathRequest,
    BinaryPathTest,
    SystemBinariesSubsystem,
    find_binary,
)
from pants.engine.fs import CreateDigest, Digest, FileContent, MergeDigests, PathGlobs
from pants.engine.internals.native_engine import FilespecMatcher
from pants.engine.intrinsics import (
    create_digest,
    digest_to_snapshot,
    execute_process,
    merge_digests,
)
from pants.engine.process import FallibleProcessResult, Process
from pants.engine.rules import collect_rules, concurrently, implicitly, rule
from pants.option.option_types import SkipOption
from pants.option.subsystem import Subsystem
from pants.util.logging import LogLevel

PYTHON_FILES = ("**/*.py",)
MARKDOWN_FILES = ("**/*.md",)

# pants-lib/defaults, next to the pants-plugins directory this module lives in. Read once
# when Pants loads the plugin; restart pantsd (or use --no-pantsd) after editing them.
_DEFAULTS_DIR = Path(__file__).resolve().parents[2] / "defaults"
_DEFAULT_CONFIGS = {
    name: (_DEFAULTS_DIR / name).read_bytes() for name in ("ruff.toml", "rumdl.toml")
}


# --------------------------------------------------------------------------------------
# Tools (subsystems: options scope = tool id)
# --------------------------------------------------------------------------------------


class RuffCheck(Subsystem):
    options_scope = "ruff-check"
    name = "ruff check"
    help = "Lint (`ruff check`) and fix (`ruff check --fix`) Python files with the local ruff."
    skip = SkipOption("lint", "fix")


class RuffFormat(Subsystem):
    options_scope = "ruff-format"
    name = "ruff format"
    help = "Format Python files with the local `ruff format` (lint: `ruff format --check`)."
    skip = SkipOption("lint", "fmt", "fix")


class Rumdl(Subsystem):
    options_scope = "rumdl"
    name = "rumdl"
    help = "Lint (`rumdl check`) and fix (`rumdl check --fix`) Markdown with the local rumdl."
    skip = SkipOption("lint", "fix")


class RuffCheckLintRequest(LintFilesRequest):
    tool_subsystem = RuffCheck  # type: ignore[assignment]
    partitioner_type = PartitionerType.CUSTOM


class RuffCheckFixRequest(FixFilesRequest):
    tool_subsystem = RuffCheck  # type: ignore[assignment]
    partitioner_type = PartitionerType.CUSTOM
    # `pants lint` uses RuffCheckLintRequest, which also reports issues ruff can't fix.
    enable_lint_rules = False


class RuffFormatRequest(FmtFilesRequest):
    tool_subsystem = RuffFormat  # type: ignore[assignment]
    partitioner_type = PartitionerType.CUSTOM
    # Lint rules stay enabled: `pants lint` fails if ruff format would change a file.


class RumdlLintRequest(LintFilesRequest):
    tool_subsystem = Rumdl  # type: ignore[assignment]
    partitioner_type = PartitionerType.CUSTOM


class RumdlFixRequest(FixFilesRequest):
    tool_subsystem = Rumdl  # type: ignore[assignment]
    partitioner_type = PartitionerType.CUSTOM
    # `pants lint` uses RumdlLintRequest, which also reports issues rumdl can't fix.
    enable_lint_rules = False


# --------------------------------------------------------------------------------------
# Running a local tool
# --------------------------------------------------------------------------------------


@dataclass(frozen=True)
class LocalToolRequest:
    binary_name: str


@dataclass(frozen=True)
class LocalTool:
    path: str
    fingerprint: str


@rule(desc="Finding a local tool", level=LogLevel.DEBUG)
async def find_local_tool(
    request: LocalToolRequest, system_binaries: SystemBinariesSubsystem.EnvironmentAware
) -> LocalTool:
    binary_request = BinaryPathRequest(
        binary_name=request.binary_name,
        search_path=system_binaries.system_binary_paths,
        test=BinaryPathTest(args=["--version"]),
    )
    paths = await find_binary(binary_request, **implicitly())
    path = paths.first_path_or_raise(
        binary_request, rationale=f"run {request.binary_name} (sandbox_lint)"
    )
    return LocalTool(path=path.path, fingerprint=path.fingerprint)


@dataclass(frozen=True)
class ConfigRequest:
    local_file: str  # in the build root, e.g. ".ruff.toml"
    default_file: str  # in pants-lib/defaults, e.g. "ruff.toml"


@dataclass(frozen=True)
class Config:
    digest: Digest
    path: str


@rule(desc="Finding the lint config", level=LogLevel.DEBUG)
async def find_config(request: ConfigRequest) -> Config:
    local = await digest_to_snapshot(**implicitly(PathGlobs([request.local_file])))
    if local.files:
        return Config(digest=local.digest, path=request.local_file)
    path = f".sandbox_lint/{request.default_file}"
    digest = await create_digest(
        CreateDigest([FileContent(path, _DEFAULT_CONFIGS[request.default_file])])
    )
    return Config(digest=digest, path=path)


RUFF_CONFIG = ConfigRequest(local_file=".ruff.toml", default_file="ruff.toml")
RUMDL_CONFIG = ConfigRequest(local_file=".rumdl.toml", default_file="rumdl.toml")


@dataclass(frozen=True)
class RunToolRequest:
    binary_name: str
    args: tuple[str, ...]
    config: ConfigRequest
    digest: Digest
    files: tuple[str, ...]
    write_files: bool
    description: str


@rule(desc="Running a local tool", level=LogLevel.DEBUG)
async def run_tool(request: RunToolRequest) -> FallibleProcessResult:
    tool, config = await concurrently(
        find_local_tool(LocalToolRequest(request.binary_name), **implicitly()),
        find_config(request.config),
    )
    input_digest = await merge_digests(MergeDigests((request.digest, config.digest)))
    return await execute_process(
        **implicitly(
            Process(
                argv=(tool.path, *request.args, "--config", config.path, *request.files),
                input_digest=input_digest,
                output_files=request.files if request.write_files else (),
                # Part of the cache key: a different tool version reruns the process.
                env={"SANDBOX_LINT_TOOL_FINGERPRINT": tool.fingerprint},
                description=request.description,
                level=LogLevel.DEBUG,
            )
        )
    )


def _partition(files: tuple[str, ...], globs: tuple[str, ...], skip: bool) -> Partitions:
    if skip:
        return Partitions()
    matching = FilespecMatcher(includes=globs, excludes=()).matches(files)
    return Partitions.single_partition(sorted(matching)) if matching else Partitions()


# --------------------------------------------------------------------------------------
# ruff check
# --------------------------------------------------------------------------------------


@rule
async def partition_ruff_check_lint(
    request: RuffCheckLintRequest.PartitionRequest, subsystem: RuffCheck
) -> Partitions:
    return _partition(request.files, PYTHON_FILES, subsystem.skip)


@rule
async def partition_ruff_check_fix(
    request: RuffCheckFixRequest.PartitionRequest, subsystem: RuffCheck
) -> Partitions:
    return _partition(request.files, PYTHON_FILES, subsystem.skip)


@rule(desc="Lint with `ruff check`", level=LogLevel.DEBUG)
async def ruff_check_lint(request: RuffCheckLintRequest.Batch) -> LintResult:
    snapshot = await digest_to_snapshot(**implicitly(PathGlobs(request.elements)))
    result = await run_tool(
        RunToolRequest(
            binary_name="ruff",
            args=("check", "--no-cache"),
            config=RUFF_CONFIG,
            digest=snapshot.digest,
            files=snapshot.files,
            write_files=False,
            description=f"Run ruff check on {len(snapshot.files)} files.",
        )
    )
    return LintResult.create(request, result)


@rule(desc="Fix with `ruff check --fix`", level=LogLevel.DEBUG)
async def ruff_check_fix(request: RuffCheckFixRequest.Batch) -> FixResult:
    result = await run_tool(
        RunToolRequest(
            binary_name="ruff",
            args=("check", "--no-cache", "--fix"),
            config=RUFF_CONFIG,
            digest=request.snapshot.digest,
            files=request.files,
            write_files=True,
            description=f"Run ruff check --fix on {len(request.files)} files.",
        )
    )
    return await FixResult.create(request, result)


# --------------------------------------------------------------------------------------
# ruff format
# --------------------------------------------------------------------------------------


@rule
async def partition_ruff_format(
    request: RuffFormatRequest.PartitionRequest, subsystem: RuffFormat
) -> Partitions:
    return _partition(request.files, PYTHON_FILES, subsystem.skip)


@rule(desc="Format with `ruff format`", level=LogLevel.DEBUG)
async def ruff_format(request: RuffFormatRequest.Batch) -> FmtResult:
    result = await run_tool(
        RunToolRequest(
            binary_name="ruff",
            args=("format", "--no-cache"),
            config=RUFF_CONFIG,
            digest=request.snapshot.digest,
            files=request.files,
            write_files=True,
            description=f"Run ruff format on {len(request.files)} files.",
        )
    )
    return await FmtResult.create(request, result)


# --------------------------------------------------------------------------------------
# rumdl
# --------------------------------------------------------------------------------------


@rule
async def partition_rumdl_lint(
    request: RumdlLintRequest.PartitionRequest, subsystem: Rumdl
) -> Partitions:
    return _partition(request.files, MARKDOWN_FILES, subsystem.skip)


@rule
async def partition_rumdl_fix(
    request: RumdlFixRequest.PartitionRequest, subsystem: Rumdl
) -> Partitions:
    return _partition(request.files, MARKDOWN_FILES, subsystem.skip)


@rule(desc="Lint with `rumdl check`", level=LogLevel.DEBUG)
async def rumdl_lint(request: RumdlLintRequest.Batch) -> LintResult:
    snapshot = await digest_to_snapshot(**implicitly(PathGlobs(request.elements)))
    result = await run_tool(
        RunToolRequest(
            binary_name="rumdl",
            args=("check", "--no-cache"),
            config=RUMDL_CONFIG,
            digest=snapshot.digest,
            files=snapshot.files,
            write_files=False,
            description=f"Run rumdl check on {len(snapshot.files)} files.",
        )
    )
    return LintResult.create(request, result)


@rule(desc="Fix with `rumdl check --fix`", level=LogLevel.DEBUG)
async def rumdl_fix(request: RumdlFixRequest.Batch) -> FixResult:
    result = await run_tool(
        RunToolRequest(
            binary_name="rumdl",
            args=("check", "--no-cache", "--fix"),
            config=RUMDL_CONFIG,
            digest=request.snapshot.digest,
            files=request.files,
            write_files=True,
            description=f"Run rumdl check --fix on {len(request.files)} files.",
        )
    )
    return await FixResult.create(request, result)


def rules():
    return [
        *collect_rules(),
        *RuffCheckLintRequest.rules(),
        *RuffCheckFixRequest.rules(),
        *RuffFormatRequest.rules(),
        *RumdlLintRequest.rules(),
        *RumdlFixRequest.rules(),
    ]
