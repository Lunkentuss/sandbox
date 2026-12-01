# `::` means all files and targets in the project.

.PHONY: lint
lint:
	pants lint ::

.PHONY: test
test: lint

.PHONY: fix
fix:
	pants fix ::

.PHONY: clean
clean:
	rm -rf dist .pants.d .pids
