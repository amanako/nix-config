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

    # Multiple breakages, fragile package.
    userPackageChannels.anki = "nixpkgs-stable";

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
