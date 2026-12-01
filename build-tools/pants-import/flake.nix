{
  description = "pants-import: Pants project linted with the plugin from pants-lib";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # The dev shell of ../pants-lib, which provides pants, python3, ruff and rumdl.
    # From another repository use "github:Lunkentuss/sandbox?dir=build-tools/pants-lib".
    pants-lib = {
      url = "path:../pants-lib";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      pants-lib,
    }:
    let
      systems = builtins.attrNames pants-lib.devShells;
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          inputsFrom = [ pants-lib.devShells.${pkgs.stdenv.hostPlatform.system}.default ];
        };
      });
    };
}
