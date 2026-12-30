{noctalia-shell, ...}: {
  noctalia-shell.nplugins.official = {
    includes = [noctalia-shell.entry];

    # This should prevent plugins appearing in bar every time when restarting.
    # Unfortunately for the first time this is inescapable.
    # Rebooting should persisting the directory, stopping the issue.
    persistUser.directories = [
      ".config/noctalia/plugins"
    ];

    hm = {lib, ...}: {
      programs.noctalia-shell = {
        plugins = let
          noctaliaPluginURL = "https://github.com/noctalia-dev/noctalia-plugins";
        in {
          sources = [
            {
              enabled = true;
              name = "Official Noctalia Plugins";
              url = noctaliaPluginURL;
            }
          ];

          states = let
            officialPlugins = [
              "battery-actions"
              "clipper"
              "polkit-agent"
              "keybind-cheatsheet"
            ];
          in
            lib.genAttrs officialPlugins (_: {
              enabled = true;
              sourceUrl = noctaliaPluginURL;
            });

          version = 2;
        };

        pluginSettings.clipper.fullscreenMode = true;

        settings.plugins = {
          autoUpdate = true;
          notifyUpdates = true;
        };
      };
    };
  };
}
