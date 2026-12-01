# please-lib from the sibling directory, as the subrepo ///please_lib. The path
# is relative to this repo's root. (Please's new_local_repository() would be the
# obvious choice, but in v17 it ignores `path`, so this calls subrepo() directly.)
subrepo(
    name = "please_lib",
    path = "../please-lib",
)

# From another repository: fetch please-lib from GitHub at a pinned commit
# instead (replace the subrepo above with this one).
#
# github_repo(
#     name = "please_lib",
#     repo = "Lunkentuss/sandbox",
#     revision = "<commit>",
#     strip_prefix = "sandbox-<commit>/build-tools/please-lib",
#     hashes = ["<sha256 of the archive>"],
# )

subinclude("///please_lib//build_defs:python")

# Assumes the standard layout: main.py, **/*.py, **/*.md. Without a .ruff.toml or
# .rumdl.toml here, the linters use please-lib's default configs.
# Creates :hello (plz run //:hello), :smoke_test, the lint_* tests (plz lint) and
# the fix_* targets with :fix (plz fix).
python_project(
    name = "hello",
    main = "main.py",
)
