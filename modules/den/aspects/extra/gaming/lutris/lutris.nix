{lib, ...}: {
  den.aspects.extra.gaming.lutris = {
    description = ''
      Lutris is a video game preservation platform aiming to
      keep your video game collection up and running for the years to come.

      Games run in a bubblewrap FHS sandbox, so this aspect injects GameMode's
      client libraries into that sandbox. Include the `gamescope` subaspect to
      also inject a gamescope wrapper with FSR defaults.
    '';

    # Settings, banners, games, runners, runtime packages etc. The Lutris config
    # dir holds per-game GameMode options, so persist it as well.
    persistUser.directories = [
      ".config/lutris"
      ".local/share/lutris"
    ];

    # Collected by this aspect's hm lambda into a single Lutris derivation, so
    # the gamescope subaspect can add its wrapper without replacing the package.
    lutrisSandbox = {
      packages = [(p: [p.gamemode])];
      libraries = [(p: [p.gamemode.lib])];
    };

    provides.to-hosts.nixos.programs.gamemode.enable = true;

    hm = {
      pkgs,
      lutrisSandbox,
      ...
    }: let
      # Regular lutris package (pkgs.lutris) enables steam support.
      # This will crash if steam is not in unfree predicate builder, like in `den.aspects.extra.gaming.steam`.
      # Overriding `pkgs.lutris` directly keeps the free variant while allowing
      # extraPkgs/extraLibraries to be injected into the FHS sandbox.
      lutris = pkgs.lutris.override {
        steamSupport = false;
        extraPkgs = p:
          lutrisSandbox
          |> lib.concatMap (entry:
            entry.packages
            |> lib.concatMap (inject: inject p));
        extraLibraries = p:
          lutrisSandbox
          |> lib.concatMap (entry:
            entry.libraries
            |> lib.concatMap (inject: inject p));
      };
    in {
      home.packages = [lutris];
    };
  };
}
