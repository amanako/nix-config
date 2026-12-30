{dms, ...}: {
  dms.settings.window = {
    includes = [dms.entry];

    hm.programs.dank-material-shell.settings = {
      wallpaperFillMode = "Fill";

      blurredWallpaperLayer = false;
      blurWallpaperOnOverview = false;

      # Disable builtin wallpapers
      screenPreferences = {
        wallpaper = [];
      };

      spotlightCloseNiriOverview = true;
      niriOverviewOverlayEnabled = true;

      cornerRadius = 12;
      popupTransparency = 1;
    };
  };
}
