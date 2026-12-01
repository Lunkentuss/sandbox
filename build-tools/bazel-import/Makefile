# Targets can also be written as full labels, e.g. `bazel test //:lint` instead of `bazel test lint`.

.PHONY: test
test:
	bazel test //...

.PHONY: lint
lint:
	bazel test lint

.PHONY: fix
fix:
	bazel run fix

.PHONY: run
run:
	bazel run hello

.PHONY: clean
clean:
	bazel clean
