{lib, ...}: {
  den.aspects.utilities.anki = {
    description = ''
      Anki is a flashcard program that helps you spend more time on challenging material, and less on what you already know.
    '';

    # Supposing that one user doesn't want multiple profiles.
    # Also recommended by upstream: https://docs.ankiweb.net/profiles.html#profiles.
    userSettings = {user, ...}: {
      profileName = lib.mkOption {
        type = lib.types.str;
        default = user.userName;
        example = "flashcardMaster";
        description = "Name to use for the Anki profile";
      };
    };

    persistUser.directories = [
      # Backups, addons and profiles
      ".local/share/Anki2"
    ];

    # Don't pin Anki to another channel: it loads the GPU drivers in
    # /run/opengl-driver, built against the system's glibc, so an older glibc
    # fails to load them (VA-API and EGL) and Anki falls back to software rendering.

    hm = {
      user,
      pkgs,
      ...
    }: let
      cfg = user.settings.utilities.anki;
    in {
      programs.anki = {
        enable = true;
        addons = with pkgs; [
          ankiAddons.anki-connect
        ];

        profiles."${cfg.profileName}".default = true;

        hideTopBar = true;
        hideTopBarMode = "fullscreen";
        hideBottomBar = true;
        hideBottomBarMode = "fullscreen";

        minimalistMode = true;
        style = "native";
        theme = "followSystem";
      };
    };
  };
}
