# Build definitions for other repos to subinclude, e.g.
#   subinclude("///please_lib//build_defs:python")
filegroup(
    name = "lint",
    srcs = ["lint.build_defs"],
    visibility = ["PUBLIC"],
)

# python.build_defs subincludes lint.build_defs itself.
filegroup(
    name = "python",
    srcs = ["python.build_defs"],
    deps = [":lint"],
    visibility = ["PUBLIC"],
)
