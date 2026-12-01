{
  description = "buck2-lib: reusable Buck2 lint tests using local ruff and rumdl";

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
      # `nix develop` gives a shell with Buck2, Python and the linters the rules
      # take from PATH (see lint.bzl), plus bash with tab completion for buck2
      # commands and targets (e.g. `buck2 test :lint_<TAB>`). Consumers can reuse
      # it via inputsFrom, which also merges the shellHook.
      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.bashInteractive # bash with programmable completion (stdenv's bash has none)
            pkgs.bash-completion
            pkgs.buck2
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
              source <(buck2 completion bash)
            fi
          '';
        };
      });
    };
}
