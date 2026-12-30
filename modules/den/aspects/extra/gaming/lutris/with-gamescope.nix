{
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.extra.gaming.lutris.with-gamescope = {
    description = ''
      Gamescope upscaling addition to lutris base aspect. Injects
      a gamescope wrapper with FSR defaults into the FHS sandbox.
      Resolution and window mode stay per-game in Lutris; see
      gamescope-upscaling.md for setup.
    '';

    includes = [den.aspects.extra.gaming.lutris];

    userSettings = {
      upscale = mkOption {
        type = types.submodule {
          options = {
            fsrSharpness = mkOption {
              type = types.ints.between 0 20;
              default = 2;
              example = 4;
              description = "FSR sharpness level, where 0 is the sharpest and 20 is the softest.";
            };

            extraFlags = mkOption {
              type = types.listOf types.str;
              default = [];
              example = ["--x11"];
              description = "Additional flags passed to gamescope before the game command.";
            };
          };
        };
        default = {};
        example = {
          fsrSharpness = 4;
          extraFlags = ["--x11"];
        };
        description = "Defaults injected into the gamescope binary used by Lutris.";
      };
    };

    # Lutris detects gamescope via PATH inside its FHS sandbox. Adding a wrapper
    # there makes that lookup use the Nix-configured defaults.
    lutrisSandbox = {
      user,
      pkgs,
      ...
    }: let
      cfg = user.settings.extra.gaming.lutris.with-gamescope.upscale;

      gamescopeFlags =
        [
          "-F"
          "fsr"
          "--fsr-sharpness"
          (toString cfg.fsrSharpness)
        ]
        ++ cfg.extraFlags;

      gamescope = pkgs.writeShellScriptBin "gamescope" ''
        exec ${lib.getExe (pkgs.gamescope_git or pkgs.gamescope)} ${lib.escapeShellArgs gamescopeFlags} "$@"
      '';
    in {
      packages = [(_: [gamescope])];
    };

    # capSysNice stays off (see the steam aspect): bubblewrap strips
    # CAP_SYS_NICE from nested gamescope, so the "No CAP_SYS_NICE" warning is
    # expected and harmless.
    provides.to-hosts.nixos.programs.gamescope = {
      enable = true;
      capSysNice = lib.mkForce false;
    };
  };
}
