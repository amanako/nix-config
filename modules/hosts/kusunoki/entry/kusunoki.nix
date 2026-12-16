{
  den.hosts.x86_64-linux.kusunoki = {
    settings = {
      basic.time.timeZone = "Europe/Belgrade";

      extra.stylix-host.base-settings = {
        theme = "gruvbox-material-dark-hard";
      };

      extra.performance.cachyos-kernel = {
        variant = "bore";
        lto = true;
        uarch = "zen4";
      };

      core = {
        disks = {
          disko-collector.devicePath = "/dev/disk/by-id/nvme-SAMSUNG_MZVLQ512HBLU-00B00_S6F5NS0T325504";
          esp.size = "2G";
          swap.size = "24G";
        };

        impermanence = {
          btrfs.disk-partition = "/dev/disk/by-id/nvme-SAMSUNG_MZVLQ512HBLU-00B00_S6F5NS0T325504-part2";
          persistenceDir = "/persist";
          mountHomeDir = false;
        };

        display-managers.ly.batteryID = "BAT1";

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

        hardware = {
          deviceType = "laptop";

          gpus = [
            {
              manufacturer = "nvidia";
              busId = "PCI:0@1:0:0";
            }
            {
              manufacturer = "amd";
              busId = "PCI:0@5:0:0";
            }
          ];

          nvidia = {
            primeMode = "offload";
            package = "latest";
          };
        };
      };

      security = {
        sops-host.ageKeyFile = "/var/lib/sops-nix/main-key.txt";
        tailscale.exitNode = "kintoru";
      };
    };
  };
}
