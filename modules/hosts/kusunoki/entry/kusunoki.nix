{
  den.hosts.x86_64-linux.kusunoki = {
    settings = {
      basic.time.timeZone = "Europe/Belgrade";

      extra.stylix.base-settings = {
        theme = "gruvbox-material-dark-hard";
      };

      extra.performance.cachyos-kernel = {
        variant = "bore";
        lto = true;
        uarch = "x86_64-v3";
      };

      core = {
        disks = {
          disko-collector = {
            devicePath = "/dev/disk/by-id/nvme-SAMSUNG_MZVLQ512HBLU-00B00_S6F5NS0T325504";
            # Installed before labels had the host's name in them.
            diskName = "main";
          };
          esp.size = "2G";
          swap.size = "24G";
        };

        impermanence = {
          btrfs.disk-partition = "/dev/disk/by-id/nvme-SAMSUNG_MZVLQ512HBLU-00B00_S6F5NS0T325504-part2";
          persistenceDir = "/persist";
          mountHomeDir = false;
        };

        display-managers.ly.batteryID = "BAT1";
        power-management.tlp.powerSavingProfile = "quiet";

        boot.limine.branding = "Paranoia";
        boot.limine.wallpapers = [
          {
            url = "https://cdn.cloudflare.steamstatic.com/steam/apps/2712550/library_hero.jpg";
            hash = "sha256-gcVUDQ9YXgA9fB5Mn8yqPfEwP2OSX9ssrNwLYcwN+cI=";
          }
          {
            url = "https://w.wallhaven.cc/full/yq/wallhaven-yqg6r7.jpg";
            hash = "sha256-RI/KERuKYPLcIpjawRsElocoOtEcZy6UR/D4dqoLqSg=";
          }
        ];

        hardware.nvidia = {
          primeMode = "offload";
          package = "latest";
        };
      };

      security = {
        sops = {
          ageKeyFile = "/var/lib/sops-nix/main-key.txt";
          publicKey = "age1ctptalgwuhp7cw2q0p5cr9lfnhqs8gxa96swn4laae3djzrja5zqysdpcg";
        };
        tailscale.exitNode = "kintoru";
      };
    };
  };
}
