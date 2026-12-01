# Targets are relative to this directory: `buck2 test :lint` is short for `buck2 test //:lint`.

# The buck2_lib cell (see .buckconfig): a symlink to the sibling buck2-lib directory.
LIB := third_party/buck2_lib

.PHONY: test
test: $(LIB)
	buck2 test //...

.PHONY: lint
lint: $(LIB)
	buck2 test :lint

.PHONY: fix
fix: $(LIB)
	buck2 run :fix

.PHONY: run
run: $(LIB)
	buck2 run :hello

.PHONY: clean
clean:
	buck2 clean

$(LIB):
	ln -sfn "$(abspath ../buck2-lib)" $@
