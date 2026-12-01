# Pants Lib

This directory illustrates reusable [Pants](https://www.pantsbuild.org) functionality that
other Pants projects can import, the Pants counterpart of `../bazel-lib`. It is a Pants
plugin, `sandbox_lint` in `pants-plugins/`, which adds these tools to Pants' own `lint`
and `fix` goals:

| Tool id       | `pants lint`          | `pants fix`           |
| ------------- | --------------------- | --------------------- |
| `ruff-check`  | `ruff check`          | `ruff check --fix`    |
| `ruff-format` | `ruff format --check` | `ruff format`         |
| `rumdl`       | `rumdl check`         | `rumdl check --fix`   |

The tools work on files, not targets: `pants lint ::` checks every `*.py` and `*.md` file
in the project, with no BUILD targets needed. Pants runs the tools in parallel. `pants fix`
runs fixers before formatters and chains tools that touch the same files, so
`ruff check --fix` runs before `ruff format` while rumdl fixes the Markdown in parallel.
Run a single tool with `--only`, e.g. `pants lint --only=rumdl ::`.

The tools are the locally installed `ruff` and `rumdl`, found on the `PATH`. Their
`--version` output is part of each run's cache key, so a different version reruns them.
Each tool uses the project's `.ruff.toml` or `.rumdl.toml` if it has one in its build
root, and otherwise the defaults shipped here in `defaults/`.

The plugin also provides a `python_project` BUILD macro that creates a run target and a
smoke test for a `main.py`, both using the local `python3`. See `../pants-import` for a
project that uses all of this.

Usage from another project's `pants.toml`:

```toml
[GLOBAL]
pythonpath = ["%(buildroot)s/../pants-lib/pants-plugins"]
backend_packages = ["pants.backend.shell", "sandbox_lint"]

[system-binaries]
system_binary_paths = ["<PATH>"]
```

The following commands lint and fix this directory's own files (the README and the
plugin's code) with the plugin itself. Make sure you have `nix` with flakes enabled, or
`pants`, `ruff` and `rumdl` on `PATH`. The first run downloads Pants and the Python it
runs on.

```Makefile
nix develop # Shell with pants, python3, ruff and rumdl
make lint   # pants lint ::
make fix    # pants fix ::
```
