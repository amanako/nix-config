{
  amanako,
  den,
  lib,
  inputs,
  ...
}: let
  mergeWithDefaults = settings:
    lib.mkMerge (settings
      ++ [
        {
          enable = lib.mkDefault true;
          autoEnable = true;
          enableReleaseChecks = false;
        }
      ]);

  includesStylix = scope: amanako.lib.includesAspect scope den.aspects.extra.stylix;
in {
  flake-file.inputs.stylix.url = "github:nix-community/stylix";

  den.aspects.extra.stylix = {
    description = ''
      System-wide colour theme management using base16 schemes, powered by nix.
      A host including it themes itself and sends it to its users with Home
      Manager. A user opts out with `excludes = [den.aspects.extra.stylix];`,
      and can include it on a host without it.
    '';

    includes = [
      den.aspects.extra.stylix.base-settings
    ];

    provides.to-users = {user, ...}:
      lib.optionalAttrs (lib.elem "homeManager" user.classes) {
        includes = [
          den.aspects.extra.stylix
        ];
      };

    nixos = {
      host,
      stylixNixOSSettings,
      ...
    }: {
      imports = [inputs.stylix.nixosModules.stylix];

      stylix = mergeWithDefaults stylixNixOSSettings;

      # Stylix's NixOS module themes every Home Manager user (`autoImport`,
      # `followSystem`). Turn it off for those who don't have the aspect, by
      # opting out.
      home-manager.users =
        host.users
        |> lib.filterAttrs (_: user:
          lib.elem "homeManager" user.classes
          && !(includesStylix {
            inherit host;
            entity = user;
          }))
        |> lib.mapAttrs' (_: user: lib.nameValuePair user.userName {stylix.enable = false;});
    };

    hm = {
      host,
      stylixHMSettings,
      ...
    }: {
      # On a host with stylix, its NixOS module already imports the Home Manager one.
      imports = lib.optional (!(includesStylix {inherit host;})) inputs.stylix.homeModules.stylix;

      stylix = mergeWithDefaults stylixHMSettings;
    };
  };
}
