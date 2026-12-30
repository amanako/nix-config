{
  amanako,
  den,
  ...
}: {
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

    # Steam downloads these again. Saves of Windows games are in `compatdata`.
    backupExcludeUser.paths =
      ["common" "downloading" "shadercache" "temp"] |> map (directory: ".local/share/Steam/steamapps/${directory}");

    provides.to-hosts.nixos = {
      host,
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

        steam =
          {
            enable = true;
            protontricks.enable = true;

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
          }
          # `optimizations` also declares this option. Without it, even a
          # `lib.mkIf false` here fails with "option does not exist".
          // lib.optionalAttrs (amanako.lib.includesAspect {
              inherit host;
              entity = user;
            }
            den.aspects.extra.gaming.optimizations) {
            platformOptimizations.enable = true;
          };
      };
    };
  };
}
