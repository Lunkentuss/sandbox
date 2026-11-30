.PHONY: test
test:
	bazel test //:hello_test

.PHONY: lint-python
lint-python:
	bazel test //:hello_ruff

.PHONY: lint-markdown
lint-markdown:
	bazel test //:hello_rumdl

.PHONY: run
run:
	bazel run //:hello

.PHONY: clean
clean:
	bazel clean
