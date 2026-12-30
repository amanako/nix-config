{
  zen-browser,
  inputs,
  lib,
  ...
}: let
  prefersZen = user: user.preferences.browser != null && lib.hasPrefix "zen" user.preferences.browser;
in {
  # Add a namespace accessible under zen-browser, false meaning it's not exposed as flake output
  imports = [(inputs.den.namespace "zen-browser" false)];

  flake-file.inputs.zen-browser.url = "github:0xc000022070/zen-browser-flake";

  zen-browser.full = {
    description = "Full aggregator for the Zen Browser aspects, including all sub-aspects.";

    includes = [
      zen-browser._
      zen-browser.search._
    ];
  };

  zen-browser.entry = {
    description = "Zen Browser — a Firefox-based browser focused on privacy and customization.";

    includes = [
      zen-browser.profileSettingsCollector
    ];

    niriSettings = {user, ...}:
      lib.optionalAttrs (prefersZen user) {
        spawn-at-startup = [
          {
            command = [(lib.removeSuffix "-official" user.preferences.browser)];
          }
        ];
      };

    persistUser = {user, ...}: {
      directories = [
        ".config/zen/${user.userName}"
      ];
    };

    stylixHMSettings = {user, ...}: {
      targets."zen-browser".profileNames = [user.settings.zen-browser.profileSettingsCollector.profileName];
    };

    hm = {user, ...}: let
      inherit (user.preferences) browser;
      isZenPreferred = prefersZen user;

      # The binary is named `zen-twilight` for both the `twilight` and the
      # `twilight-official` variant, so the module is picked by the preference.
      variant =
        if isZenPreferred
        then lib.removePrefix "zen-" browser
        else "beta";
    in {
      imports = [
        inputs.zen-browser.homeModules.${variant}
      ];

      programs.zen-browser = {
        enable = true;
        setAsDefaultBrowser = isZenPreferred;
      };

      xdg.mimeApps = lib.optionalAttrs isZenPreferred {
        defaultApplications = {
          "text/plain" = [];
          "application/json" = [];
        };
        associations.added = {
          "text/plain" = [];
          "application/json" = [];
        };
      };

      home.sessionVariables.BROWSER = lib.mkIf isZenPreferred browser;
    };
  };
}
