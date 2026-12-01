{
  description = "buck2-import: Buck2 project linted with rules from buck2-lib";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # The dev shell of ../buck2-lib, which provides buck2, python3, ruff and rumdl.
    # From another repository use "github:Lunkentuss/sandbox?dir=build-tools/buck2-lib".
    buck2-lib = {
      url = "path:../buck2-lib";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    {
      self,
      nixpkgs,
      buck2-lib,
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
          inputsFrom = [ buck2-lib.devShells.${pkgs.stdenv.hostPlatform.system}.default ];

          # The buck2_lib cell (see .buckconfig) is a symlink to ../buck2-lib. Create
          # it when the shell starts in this directory, as `make` does.
          shellHook = ''
            if [[ -f .buckconfig && -d ../buck2-lib && ! -e third_party/buck2_lib ]]; then
              ln -sfn "$(cd ../buck2-lib && pwd)" third_party/buck2_lib
            fi
          '';
        };
      });
    };
}
