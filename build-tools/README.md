# Build Tools

This directory compares four build tools, [Bazel](https://bazel.build),
[Please](https://please.build), [Pants](https://www.pantsbuild.org) and
[Buck2](https://buck2.build), by solving the same task with each of them: lint and fix
Python and Markdown files with [ruff](https://docs.astral.sh/ruff/) and
[rumdl](https://github.com/rvben/rumdl), using the linters installed locally rather than
ones downloaded by the build tool.

For each tool there is a library that provides the lint and fix steps and a project that
imports it from the sibling directory:

| Directory       | What it is                                                       |
| --------------- | ---------------------------------------------------------------- |
| `bazel-lint`    | Bazel, everything in a single project (the first experiment)     |
| `bazel-lib`     | Bazel module with lint and fix macros                            |
| `bazel-import`  | Bazel project that imports `bazel-lib`                           |
| `please-lib`    | Please build definitions with lint and fix rules                 |
| `please-import` | Please project that imports `please-lib`                         |
| `pants-lib`     | Pants plugin that adds the linters to the `lint` and `fix` goals |
| `pants-import`  | Pants project that loads the `pants-lib` plugin                  |
| `buck2-lib`     | Buck2 cell with lint and fix rules                               |
| `buck2-import`  | Buck2 project that uses `buck2-lib` as a cell                    |

Each directory has its own `README.md`, `Makefile` and `flake.nix`. `nix develop` in a
directory gives a shell with the build tool, `python3`, `ruff`, `rumdl` and bash tab
completion. `make test` here runs the checks of every project, each in its own shell.

## Common Design

All four libraries follow the same conventions:

- **Lint**: `ruff check`, `ruff format --check` and `rumdl check` as cacheable checks,
  named `lint_ruff`, `lint_ruff_format` and `lint_rumdl` where the tool has targets, and
  one command that runs all of them in parallel.
- **Fix**: `ruff check --fix` followed by `ruff format` (in order, as both rewrite the same
  files) and `rumdl check --fix`, named `fix_ruff` and `fix_rumdl`, and one command that
  runs all fixes in parallel. Fixes write to the source tree.
- **Conventions over arguments**: one `python_project(name = "hello", main = "main.py")`
  call creates everything. Sources default to all `*.py` and `*.md` files, and configs to
  the project's `.ruff.toml` and `.rumdl.toml`, falling back to defaults shipped in the
  library's `defaults/` directory.
- **Program**: `hello` runs `main.py` with the local `python3`, and `smoke_test` runs it as
  a test.

## Commands

| Task        | Bazel                  | Please                  | Pants                             | Buck2                   |
| ----------- | ---------------------- | ----------------------- | --------------------------------- | ----------------------- |
| All tests   | `bazel test //...`     | `plz test`              | `pants lint test ::`              | `buck2 test //...`      |
| All lint    | `bazel test lint`      | `plz lint`              | `pants lint ::`                   | `buck2 test :lint`      |
| One linter  | `bazel test lint_ruff` | `plz test //:lint_ruff` | `pants lint --only=ruff-check ::` | `buck2 test :lint_ruff` |
| All fixes   | `bazel run fix`        | `plz fix`               | `pants fix ::`                    | `buck2 run :fix`        |
| Run program | `bazel run hello`      | `plz run //:hello`      | `pants run :hello`                | `buck2 run :hello`      |

The `make test`, `make lint`, `make fix` and `make run` targets in each `*-import`
directory wrap these.

## Comparison

### How Each Tool Solves It

| Aspect                           | Bazel                               | Please                               | Pants                          | Buck2                                 |
| -------------------------------- | ----------------------------------- | ------------------------------------ | ------------------------------ | ------------------------------------- |
| Version                          | 7.6.0 (nixpkgs)                     | 17.35.1 (release binary)             | 2.33.2 (`scie-pants` launcher) | 2026-11-14 (nixpkgs)                  |
| Importing the library            | `bazel_dep` + `local_path_override` | `subrepo(path = ...)` + `subinclude` | Plugin on `pythonpath`         | Cell, via a symlink in `third_party/` |
| From another repository          | `archive_override` (GitHub archive) | `github_repo`                        | Checkout or submodule          | Git submodule                         |
| All lint checks                  | `test_suite` by tag                 | Test label + alias                   | Built-in `lint` goal           | `test_suite`-like target              |
| Parallel fixes                   | `rules_multirun` (dependency)       | `plz run parallel` (built in)        | Built-in `fix` goal            | Own runner rule                       |
| Local linters                    | Repository rule wrapping the binary | `PATH` passed to the tests           | System binaries                | Called by name from `PATH`            |
| New linter version reruns checks | Yes, binary is an input             | Yes, if `PATH` changes               | Yes, `--version` is hashed     | Always reruns, no test cache          |
| Tab completion                   | Commands and targets                | Commands and targets                 | Commands and options           | Commands and targets                  |

### Implementation, Daemon and Extensions

| Aspect                     | Bazel                                                     | Please                                     | Pants                                   | Buck2                                |
| -------------------------- | --------------------------------------------------------- | ------------------------------------------ | --------------------------------------- | ------------------------------------ |
| Written in                 | Java (server), C++ (client)                               | Go                                         | Rust (engine), Python (rules)           | Rust                                 |
| Daemon                     | Yes, a JVM server per workspace, exits after 3 hours idle | No                                         | Yes, `pantsd` (optional, `--no-pantsd`) | Yes, `buck2d` per project            |
| Daemon start, measured     | 2.2 s                                                     | None (18 ms per command)                   | 4.9 s                                   | 0.3 s                                |
| BUILD file language        | Starlark                                                  | Please's build language (a Python dialect) | Python syntax                           | Starlark                             |
| Extension language         | Starlark: macros, rules, repository rules                 | The build language: build defs             | Python: plugins with an async rule API  | Starlark: macros, rules, BXL scripts |
| Extensions in this example | `lint.bzl`, `python.bzl`, shell scripts                   | `lint.build_defs`, `python.build_defs`     | The plugin `sandbox_lint`               | `lint.bzl`, `python.bzl`             |

The implementation language shows mainly in startup time. Please and Buck2 are compiled to
native code: Please starts in milliseconds and needs no daemon, and Buck2's daemon starts
in a fraction of a second. Bazel runs on the JVM, which is slow to start and to warm up,
so it keeps a server running between commands. Pants' engine is written in Rust, but its
rules, including plugins like `sandbox_lint`, are Python code that the daemon loads at
start, which makes it the slowest to start. Once their daemons are running, all four
answer in well under 100 ms here.

The extension languages differ in power and safety. Starlark (Bazel and Buck2) and Please's
build language are restricted dialects of Python: no file or network access and no
arbitrary imports, which keeps evaluation deterministic and fast and makes the results
easy to cache. Pants plugins are ordinary Python, so they can use any Python library,
but they are written against Pants' asynchronous rule API, which is more to learn than
a macro.

### Code Size

Lines of code in the library and the importing project, without blank lines, comments and
docstrings, and without docs, lock files and the example program:

| Tool   | Build logic | Config | Nix | Makefiles | Other | Total |
| ------ | ----------- | ------ | --- | --------- | ----- | ----- |
| Bazel  | 186         | 43     | 70  | 24        | 21    | 344   |
| Please | 155         | 58     | 114 | 24        | 15    | 366   |
| Buck2  | 206         | 64     | 74  | 27        | 14    | 385   |
| Pants  | 266         | 22     | 101 | 26        | 19    | 434   |

Bazel needs the least code in total, partly because it comes from nixpkgs, while the
Please and Pants flakes have to fetch and pin release binaries. Please needs the least
build logic, as `plz run` already runs in the repository with the caller's environment;
Bazel needs extra glue to wrap local binaries and to escape its sandbox when fixing. Buck2
needs its own rule for running commands in parallel or in order. Pants needs almost no
configuration but the most logic: a plugin written against its rule API, the hardest of the
four to read.

### Speed

Medians of three runs of the `*-import` projects in `nix develop`, with warm caches:

| Tool   | First command (daemon start) | Nothing changed | After an edit | All fixes |
| ------ | ---------------------------- | --------------- | ------------- | --------- |
| Please | 18 ms                        | 22 ms           | 36 ms         | 61 ms     |
| Buck2  | 292 ms                       | 39 ms           | 39 ms         | 51 ms     |
| Pants  | 4 941 ms                     | 72 ms           | 83 ms         | 70 ms     |
| Bazel  | 2 166 ms                     | 89 ms           | 135 ms        | 527 ms    |

The linters take only milliseconds here, so this mostly measures each tool's own overhead.
Please has no daemon to start. Buck2, Pants and Bazel start one on the first command and
are fast afterwards. Buck2 reruns the lint tests every time, as it does not cache test
results locally. Bazel's fix is the slowest, as `multirun` starts a Python runner. Large
repositories and remote caching are not covered by these numbers.

### Trade-offs

- **Bazel**: the most complete and widely used, with a registry of modules (such as
  `rules_lint`, which would replace most of this code). Using local binaries goes against
  its hermetic design and needs the most workarounds.
- **Please**: small, fast and simple, with useful built-ins (`plz run parallel`, aliases).
  It is not in nixpkgs, its ecosystem is small, and `new_local_repository` is broken in
  version 17.
- **Pants**: linting and fixing are first-class goals, so no lint or fix targets are needed
  at all, and it supports ruff natively. Custom tools need a Python plugin, the daemon is
  slow to start, and it downloads its own Python and Pants release on first use.
- **Buck2**: fast and Starlark-based like Bazel, with a bundled prelude. Cells must be
  inside the project, so the library needs a symlink or submodule, test results are not
  cached locally, and it has fewer ready-made rules for this kind of task.

For this task, Please is the simplest and fastest, and Pants the most natural fit, as lint
and fix are built-in goals. Bazel and Buck2 pay off more in large repositories that need
hermetic, remotely cached builds.
