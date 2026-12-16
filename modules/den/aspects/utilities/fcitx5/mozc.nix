{den, ...}: {
  den.aspects.utilities.fcitx5.mozc = {
    description = ''
      Configure mozc for fcitx5.
      Mozc is a Japanese Input Method Editor (IME) designed for multi-platform such as Android OS,
      Apple macOS, Chromium OS, GNU/Linux and Microsoft Windows. This open source project originates from Google Japanese Input.
    '';

    includes = [
      den.aspects.utilities.fcitx5
    ];

    fcitx5Settings = {pkgs, ...}: {
      addons = with pkgs; [
        # Package with strongest dictionary.
        fcitx5-mozc-ut
      ];

      groups = ["mozc"];
    };
  };
}
