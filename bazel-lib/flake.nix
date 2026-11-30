{
  description = "bazel-lib: reusable Bazel lint tests using local ruff and rumdl";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      # `nix develop` gives a shell with Bazel, Python and the linters the macros take
      # from PATH (see local_tool.bzl). Consumers can reuse it via inputsFrom.
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.bazel
            pkgs.python3
            pkgs.ruff
            pkgs.rumdl
          ];
        };
      });
    };
}
