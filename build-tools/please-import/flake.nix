{
  description = "please-import: Please project linted with build definitions from please-lib";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # The dev shell of ../please-lib, which provides plz, python3, ruff and rumdl.
    # From another repository use "github:Lunkentuss/sandbox?dir=build-tools/please-lib".
    please-lib = {
      url = "path:../please-lib";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      please-lib,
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
          inputsFrom = [ please-lib.devShells.${pkgs.stdenv.hostPlatform.system}.default ];
        };
      });
    };
}
