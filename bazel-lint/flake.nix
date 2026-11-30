{
  description = "bazel-lint: Bazel project linted with local ruff and rumdl";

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
      # `nix develop` gives a shell with Bazel and the linters it uses from PATH
      # (see local_tool.bzl). The versions are pinned by flake.lock.
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.bazel
            pkgs.ruff
            pkgs.rumdl
          ];
        };
      });
    };
}
