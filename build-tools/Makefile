# Runs every project's checks, each in its own `nix develop` shell, e.g. `make test` or
# `make test-pants-import`. bazel-lint has no test target, so its lint target is used.

PROJECTS := bazel-lint bazel-lib bazel-import \
	please-lib please-import \
	pants-lib pants-import \
	buck2-lib buck2-import

TARGET_bazel-lint := lint

.PHONY: test
test: $(PROJECTS:%=test-%)

.PHONY: test-%
test-%:
	cd $* && nix develop -c make $(or $(TARGET_$*),test)

.PHONY: clean
clean: $(PROJECTS:%=clean-%)

.PHONY: clean-%
clean-%:
	cd $* && nix develop -c make clean
