# Targets are relative to this directory: `buck2 test :lint` is short for `buck2 test //:lint`.

.PHONY: test
test:
	buck2 test //...

.PHONY: fix
fix:
	buck2 run :fix

.PHONY: clean
clean:
	buck2 clean
