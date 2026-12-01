# Targets can also be run with the aliases from .plzconfig, e.g. `plz lint` and `plz fix`.

.PHONY: test
test:
	plz test

.PHONY: lint
lint:
	plz test --include lint

.PHONY: fix
fix:
	plz run //:fix

.PHONY: run
run:
	plz run //:hello

.PHONY: clean
clean:
	plz clean
