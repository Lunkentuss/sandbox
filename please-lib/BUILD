subinclude("//build_defs:lint")

# Lint (plz test --include lint) and fix (plz run //:fix) this repo's own
# Markdown with its own build definitions. There is no .rumdl.toml here, so they
# use defaults/rumdl.toml.
rumdl_test(name = "lint_rumdl")

rumdl_fix(name = "fix_rumdl")

fix_suite(name = "fix")
