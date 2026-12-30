{
  den,
  # Bring namespace aspects into scope when __findFile lookup won't suffice
  nixvim,
  zen-browser,
  niri,
  ...
}: {
  den.aspects.yasu = {
    includes = [
      # Include all direct subaspects created under my user
      den.aspects.yasu._

      den.aspects.utilities.anki.fleet-sync
      den.aspects.utilities.localsend
      den.aspects.utilities.fcitx5
      den.aspects.utilities.mpv
      den.aspects.utilities.youtube-tui
      den.aspects.utilities.wifitui
      den.aspects.utilities.bluetui
      den.aspects.utilities.btop
      den.aspects.sys.syncthing-client

      den.aspects.ui.wallpaper-managers.awww

      den.aspects.dev.terminal.zellij
      den.aspects.dev.terminal.kitty

      den.aspects.dev.terminal.yazi
      den.aspects.dev.terminal.yazi.plugins.chmod
      den.aspects.dev.terminal.yazi.plugins.full-border
      den.aspects.dev.terminal.yazi.plugins.piper
      den.aspects.dev.terminal.yazi.plugins.smart-enter
      den.aspects.dev.terminal.yazi.plugins.starship
      den.aspects.dev.terminal.yazi.plugins.zoom
      den.aspects.dev.terminal.opencode
      den.aspects.dev.terminal.claude-code

      den.aspects.dev.editors.helix
      den.aspects.dev.editors.passenger
      den.aspects.dev.shells.nushell
      den.aspects.dev.shells.bash
      den.aspects.dev.shells.fish
      den.aspects.dev.tools._
      den.aspects.dev.tools.starship
      den.aspects.dev.tools.jujutsu
      den.aspects.dev.tools.git

      den.aspects.ui.launchers.vicinae
      den.aspects.ui.launchers.vicinae.with-extensions
      den.aspects.utilities.pdf-viewers.zathura
      den.aspects.ui.bars.waybar
      den.aspects.ui.notifications.dunst

      den.aspects.security.ssh.with-peers
      den.aspects.security.gpg
      den.aspects.security.sops

      den.aspects.core.nix.nh
      den.aspects.core.flatpaks.sober

      den.aspects.extra.nix-utils.nix-index-database
      den.aspects.extra.gaming.optimizations
      den.aspects.extra.gaming.steam
      den.aspects.extra.gaming.lutris.with-gamescope
      den.aspects.extra.gaming.unstable-packages
      den.aspects.dev.terminal.vix

      # Works for namespaces as well
      zen-browser.full
      zen-browser.sync.account
      niri.full

      nixvim.entry
      nixvim.opts
      nixvim.keymaps
      nixvim.extras
      nixvim.extra-config
      nixvim.dependencies

      nixvim.plugins.bufferline
      nixvim.plugins.yazi
      nixvim.plugins.telescope

      nixvim.plugins.conform
      nixvim.plugins.lint
      nixvim.plugins.gitsigns
      nixvim.plugins.lazygit
      nixvim.plugins.mini

      nixvim.plugins.kitty-scrollback
      nixvim.plugins.lualine
      nixvim.plugins.rainbow-delimiters
      nixvim.plugins.which-key

      nixvim.plugins.blink-cmp
      nixvim.plugins.lsp-lines
      nixvim.plugins.masm
      nixvim.plugins.masm.with-debugger
      nixvim.plugins.lsp
      nixvim.plugins.noice
      nixvim.plugins.trouble
      nixvim.plugins.dbee
      nixvim.plugins.snacks-dashboard
      nixvim.plugins.snacks-explorer

      nixvim.plugins.treesitter
      nixvim.plugins.toggleterm
    ];

    user = {
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIPG5huz0B9qZ1gcuvMhCrc63piDJML/Hc/STMl55GWg awaremi"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBoLBkvzKBHdnEKWGtlk8bWqit8FFSgqonLBg1i/Zv7D SSH key for git-related operations"
      ];
    };

    persistUser.directories = [
      "Dev"
      "Documents"
      "Downloads"
      "Faks"
      "Pictures"
      {
        directory = "keys/ssh";
        mode = "0700";
      }
      {
        directory = "keys/gnupg";
        mode = "0700";
      }
    ];

    userSecretEnv.OPENROUTER_API_KEY.services = ["vixd"];

    hm = {
      pkgs,
      lib,
      ...
    }: {
      home.packages = with pkgs; [
        nemo
        abiword
        which
        file
        ripgrep
      ];

      programs.gpg.homedir = "/home/yasu/keys/gnupg";

      programs.ssh.settings = {
        "*" = {
          hashKnownHosts = true;
          addKeysToAgent = true;
          userKnownHostsFile = "~/keys/ssh/known_hosts";
        };
        "codeberg.org" = {
          hostname = "codeberg.org";
          user = "git";
          identityFile = "~/keys/ssh/git_ed25519";
        };
        "github.com" = {
          hostName = "github.com";
          user = "git";
          identityFile = "~/keys/ssh/git_ed25519";
        };
        # The rest comes from `sys.forgejo.with-ssh.alias`.
        forgejo.identityFile = "~/keys/ssh/git_ed25519";
      };
    };
  };
}
