# Targets can also be written as full labels, e.g. `bazel test //:ruff` instead of `bazel test ruff`.

.PHONY: lint
lint:
	bazel test //...

.PHONY: lint-python
lint-python:
	bazel test ruff

.PHONY: lint-markdown
lint-markdown:
	bazel test rumdl

.PHONY: clean
clean:
	bazel clean
