# `::` means all files and targets in the project, `:hello` the target in ./BUILD.

.PHONY: test
test:
	pants lint test ::

.PHONY: lint
lint:
	pants lint ::

.PHONY: fix
fix:
	pants fix ::

.PHONY: run
run:
	pants run :hello

.PHONY: clean
clean:
	rm -rf dist .pants.d .pids
