"""Pants plugin: lint and fix with the locally installed ruff and rumdl.

Enable it in pants.toml:

    [GLOBAL]
    pythonpath = ["%(buildroot)s/../pants-lib/pants-plugins"]
    backend_packages = ["pants.backend.shell", "sandbox_lint"]

    [system-binaries]
    system_binary_paths = ["<PATH>"]

It adds the tools ruff-check, ruff-format and rumdl to `pants lint` and `pants fix`
(see rules.py), and the python_project BUILD macro (see macros.py).
"""

from pants.build_graph.build_file_aliases import BuildFileAliases

from sandbox_lint import rules as lint_rules
from sandbox_lint.macros import PythonProject


def rules():
    return lint_rules.rules()


def build_file_aliases():
    return BuildFileAliases(context_aware_object_factories={"python_project": PythonProject})
