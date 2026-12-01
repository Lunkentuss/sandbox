{
  description = "please-lib: reusable Please lint tests using local ruff and rumdl";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      # Please is not in nixpkgs, so the official release is fetched and pinned here.
      # Keep in sync with `version` in .plzconfig, or plz warns about a version mismatch.
      pleaseVersion = "17.35.1";
      pleaseReleases = {
        "x86_64-linux" = {
          platform = "linux_amd64";
          hash = "sha256-AgEob3pGLC1iTH1VzqN0EcAA8zs6XQh7RLVs+5vasi4=";
        };
        "aarch64-linux" = {
          platform = "linux_arm64";
          hash = "sha256-6zf1D7upZ3ibDRwDNaAELqbPJJAH56nqSHZ+43/D2pE=";
        };
        "x86_64-darwin" = {
          platform = "darwin_amd64";
          hash = "sha256-coW21GGT1NAwLQX3cONDYgDEYHo6mh1Y1i3VIahnChs=";
        };
        "aarch64-darwin" = {
          platform = "darwin_arm64";
          hash = "sha256-J3scsrjWjiFzBJfwD3Wh0D/p16OoMm4QZXUcAzjXkg0=";
        };
      };
      systems = builtins.attrNames pleaseReleases;
      forAllSystems =
        f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});

      # The release binaries are statically linked, so they only need copying.
      please =
        system: pkgs:
        let
          release = pleaseReleases.${system};
        in
        pkgs.stdenvNoCC.mkDerivation {
          pname = "please";
          version = pleaseVersion;
          src = pkgs.fetchurl {
            url = "https://github.com/thought-machine/please/releases/download/v${pleaseVersion}/please_${pleaseVersion}_${release.platform}.tar.gz";
            inherit (release) hash;
          };
          sourceRoot = "please";
          dontBuild = true;
          dontStrip = true;
          installPhase = ''
            mkdir -p $out/libexec/please $out/bin
            cp -r . $out/libexec/please/
            ln -s $out/libexec/please/please $out/bin/plz
            ln -s $out/libexec/please/please $out/bin/please
          '';
        };
    in
    {
      packages = forAllSystems (
        system: pkgs: {
          please = please system pkgs;
          default = please system pkgs;
        }
      );

      # `nix develop` gives a shell with Please, Python and the linters the build
      # definitions take from PATH, plus bash with tab completion for plz commands
      # and targets. Consumers can reuse it via inputsFrom, which also merges the
      # shellHook.
      devShells = forAllSystems (
        system: pkgs: {
          default = pkgs.mkShell {
            packages = [
              pkgs.bashInteractive # bash with programmable completion (stdenv's bash has none)
              pkgs.bash-completion
              (please system pkgs)
              pkgs.python3
              pkgs.ruff
              pkgs.rumdl
            ];

            shellHook = ''
              # Only interactive shells with programmable completion need this.
              if [[ $- == *i* ]] && type complete &>/dev/null; then
                # bash-completion, unless ~/.bashrc has loaded it already.
                if ! declare -F _comp_initialize &>/dev/null; then
                  source ${pkgs.bash-completion}/share/bash-completion/bash_completion
                fi
                source <(plz --completion_script)
              fi
            '';
          };
        }
      );
    };
}
