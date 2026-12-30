{niri, ...}: {
  niri.other = {
    includes = [niri.entry];

    # Avoids rebuilding what depends on gtksourceview; the host half and the
    # reason are in `extra.stylix.base-settings`.
    stylixHMSettings.targets."gtksourceview".enable = false;

    niriSettings = {
      overview.workspace-shadow.enable = false;

      # csd = client side decoration
      # When true, windows will be rectangular and omit csd
      prefer-no-csd = false;

      # Don't show keys at startup
      hotkey-overlay.skip-at-startup = true;
    };
  };
}
