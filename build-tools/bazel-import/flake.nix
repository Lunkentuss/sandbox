{
  description = "bazel-import: Bazel project linted with macros from bazel-lib";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # The dev shell of ../bazel-lib, which provides bazel, ruff and rumdl.
    # From another repository use "github:Lunkentuss/sandbox?dir=build-tools/bazel-lib".
    bazel-lib = {
      url = "path:../bazel-lib";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      bazel-lib,
    }:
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
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ bazel-lib.devShells.${pkgs.stdenv.hostPlatform.system}.default ];
        };
      });
    };
}
