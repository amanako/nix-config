{
  perSystem = {pkgs, ...}: {
    devShells.default = pkgs.mkShell {
      packages = with pkgs; [
        alejandra
        git
        just
        luaPackages.luacheck
        markdown-toc
        mdformat
        nh
        nixd
        nodejs
        pre-commit
        prettier
        python3
        statix
        stylua
        woodpecker-cli
      ];

      shellHook = ''
        export PRE_COMMIT_HOME=$HOME/.cache/pre-commit
        # For pre commit to use pure nix packages instead of downloading
        export PRE_COMMIT_USE_NIX=1
      '';
    };
  };
}
