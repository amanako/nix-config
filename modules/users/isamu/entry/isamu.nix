{
  den.hosts.x86_64-linux.ashikaga.users.isamu = {
    isPrimaryUser = true;
    sops.agePublicKey = "age1696chm73s2vf7rk0s9w6qnup76w2pr97csjhtm48l3umztze8atqzzr9er";
    preferences = {
      browser = "zen-beta";
      term = "kitty";
      editor = "nvim";
      fileManager = "yazi";

      monofont = {
        package = "nerd-fonts.victor-mono";
        name = "VictorMono Nerd Font";
      };
    };

    settings = {
      niri = {
        binds.keyboard-backlight.device = "backlight:amdgpu_bl1";

        mirror.targetOutput = "HDMI-A-1";

        other = {
          cursorName = "catppuccin-mocha-blue-cursors";
          cursorPackage = "catppuccin-cursors.mochaBlue";
        };
      };

      dev = {
        shells.defaultShell = "fish";
        terminal.kitty.fontOptions.fontFeatures = "VictorMonoNF-Regular +ss08";

        editors.passenger = {
          theme = "Catppuccin Mocha";
          themes."Catppuccin Mocha".vscode = {
            id = "Catppuccin.catppuccin-vsc";
            theme = "Catppuccin Mocha";
            version = "3.19.0";
          };
        };

        tools.git = {
          username = "IRefactoredThat";
          email = "nikola.l.savic@protonmail.com";
          signingKey = "476A11B36C1F3A7B";
        };
      };

      ui.bars.waybar.location = "Nis";

      ui.wallpaper-managers.awww = {
        script.args = [
          "--transition-fps 60"
          "--transition-type simple"
          "--resize=fit"
        ];
      };

      nixvim.plugins.snacks-dashboard.projectDirs = [
        "~/CSharpProjects"
        "~/University"
        "~/nix-config"
      ];

      nixvim.plugins.masm.debugger.interface = "seer";
    };
  };
}
