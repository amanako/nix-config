{
  amanako,
  lib,
  zen-browser,
  ...
}: {
  zen-browser.profileSettingsCollector = {
    partOf = zen-browser.entry;

    # Reference for settings: https://zen-browser-flake.nshard.com

    # Although zen allow for multiple profiles multiple container features supersede that.
    # Therefore, one profile is made supposing multiple containers will be used in case there is a need for separation of context.
    userSettings = {user, ...}: {
      profileName = lib.mkOption {
        type = lib.types.str;
        default = user.userName;
        example = "warrior";
        description = "Name to use for profile in zen-browser.";
      };
    };

    hm = {
      zenProfileSettings,
      zenSearchEngines,
      user,
      pkgs,
      lib,
      config,
      ...
    }: let
      cfg = user.settings.zen-browser.profileSettingsCollector;

      # Contributions must agree on every setting; lists are concatenated.
      merged = zenProfileSettings |> amanako.lib.strictMerge {name = "zenProfileSettings";};

      # An engine is defined whole by one contributor; contributions naming
      # the same engine must be identical.
      engines =
        zenSearchEngines
        |> amanako.lib.strictMerge {
          name = "zenSearchEngines";
          isLeaf = path: _: lib.length path == 1;
        };
    in {
      assertions = merged.assertions ++ engines.assertions;

      programs.zen-browser.profiles.${cfg.profileName} =
        merged.value
        |> lib.recursiveUpdate
        {
          # These settings should be in sync
          bookmarks.force = config.programs.zen-browser.policies.NoDefaultBookmarks;
        }
        |> lib.recursiveUpdate {
          search.engines = let
            iconSize = "48"; # Possible values: 16, 22, 24, 32, 42, 48, 64, 84, 96
            iconBasePath = "${pkgs.papirus-icon-theme}/share/icons/Papirus/${iconSize}x${iconSize}";
            defaultIcon = "${iconBasePath}/apps/distributor-logo-nixos.svg"; # Fallback icon to use if none specified
          in
            engines.value
            |> lib.mapAttrs (name: e: {
              inherit name;
              icon =
                if e.icon != null
                then "${iconBasePath}${e.icon}"
                else defaultIcon;

              urls = [
                {
                  inherit (e) template;
                }
              ];

              definedAliases = e.aliases;
            });
        };
    };
  };
}
