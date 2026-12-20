{den, ...}: {
  den.aspects.extra.gaming.steam = {
    description = ''
      Steam is a digital distribution proprietary platform
      for PC games by the American video game studio Valve.
    '';

    includes = [
      (den.batteries.unfree [
        "steam"
        "steam-unwrapped"
        "steam-jupiter-unwrapped"
      ])
    ];

    persistUser.directories = [
      ".local/share/Steam"
    ];

    provides.to-hosts.nixos = {
      user,
      pkgs,
      lib,
      config,
      ...
    }: {
      programs = {
        # Optional but useful packages.
        gamemode = {
          enable = true;
          enableRenice = true;
        };

        gamescope = {
          enable = true;
          capSysNice = true;
        };

        steam = {
          enable = true;
          protontricks.enable = true;
          platformOptimizations.enable = true;

          fontPackages =
            config.fonts.packages
            |> builtins.filter lib.types.package.check;

          extraPackages = with pkgs; [
            gamescope
            gamescope-wsi
          ];

          extraCompatPackages = let
            pkg =
              if (user.hasAspect den.aspects.extra.bleeding-edge.chaotic)
              then pkgs.proton-cachyos-bin_edge
              else pkgs.proton-ge-bin;
          in [
            pkg
          ];
        };
      };
    };
  };
}
