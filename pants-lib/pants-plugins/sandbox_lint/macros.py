"""The python_project BUILD macro, like bazel-lib's python.bzl.

    python_project(name = "hello", main = "main.py")

creates, in the calling BUILD file's directory:

    :sources     files     all **/*.py files (inputs of the smoke test)
    :hello       run_shell_command   `pants run :hello` runs main.py with the local python3
    :smoke_test  test_shell_command  `pants test :smoke_test` runs main.py as a test

Linting and fixing need no targets: the sandbox_lint tools in rules.py work on files.
"""


class PythonProject:
    def __init__(self, parse_context):
        self._parse_context = parse_context

    def __call__(self, name: str, main: str = "main.py", **kwargs) -> None:
        command = f"python3 -B {main}"
        self._parse_context.create_object("files", name="sources", sources=["**/*.py"], **kwargs)
        self._parse_context.create_object("run_shell_command", name=name, command=command, **kwargs)
        self._parse_context.create_object(
            "test_shell_command",
            name="smoke_test",
            command=command,
            tools=["python3"],
            execution_dependencies=[":sources"],
            **kwargs,
        )
