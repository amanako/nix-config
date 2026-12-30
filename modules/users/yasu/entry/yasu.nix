{
  den.hosts.x86_64-linux.kusunoki.users.yasu = {
    isPrimaryUser = true;
    sops = {
      agePublicKey = "age19l5w7et4mzeunr6xl33aa9yapm4n70uapljcjv7q44qf3m365seqa4yprr";
      managesServers = true;
    };
    repoRoot = "/home/yasu/Dev/Projects/nix-config";

    preferences = {
      editor = "nvim";
      fileManager = "yazi";
      browser = "zen-twilight";
      term = "kitty";

      monofont = {
        package = "nerd-fonts.victor-mono";
        name = "VictorMono Nerd Font";
      };
    };

    settings = {
      niri = {
        binds.keyboard-backlight.device = "asus::kbd_backlight";

        mirror.targetOutput = "HDMI-A-1";

        other = {
          cursorName = "Capitaine Cursors (Gruvbox) - White";
          cursorPackage = "capitaine-cursors-themed";
        };
      };

      utilities.anki = {
        profileName = "yoha";
        fleet-sync.server = "kintoru";
      };

      ui = {
        wallpaper-managers.awww = {
          script.args = [
            "--transition-fps 144"
            "--transition-type wave"
            "--transition-angle 225"
            "--resize=fit"
          ];
          script.label = "wallpaper-mix";

          service.calendar = "*-*-* *:00";
        };

        bars.waybar.location = "Nis";
      };

      security.sops = {
        ageKeyFile = "keys/age/key.txt";
      };

      nixvim.plugins.snacks-dashboard.projectDirs = [
        "~/Dev/Projects"
        "~/Faks/Projects"
      ];

      nixvim.plugins.masm.with-debugger.interface = "seer";

      dev = {
        tools = {
          git = {
            username = "amanako";
            email = "git@kairi6.anonaddy.com";
            signingKey = "39476BD8508A995B";
          };

          jujutsu.signing = {
            backend = "gpg";
            key = "39476BD8508A995B";
          };
        };

        terminal.kitty.fontOptions.fontFeatures = "VictorMonoNF-Regular +ss08";
        editors.passenger.claudeCodeIntegration = true;
        shells.defaultShell = "bash";
      };
    };
  };
}
