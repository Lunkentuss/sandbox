# Creates :hello (pants run :hello), :smoke_test (pants test ::) and :sources. Linting
# and fixing need no targets: `pants lint ::` and `pants fix ::` run ruff and rumdl on all
# Python and Markdown files, with pants-lib's default configs (there is no .ruff.toml or
# .rumdl.toml here).
python_project(
    name="hello",
    main="main.py",
)
