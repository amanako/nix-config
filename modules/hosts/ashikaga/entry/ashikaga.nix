{
  den.hosts.x86_64-linux.ashikaga = {
    repoRoot = "/home/isamu/nix-config";
    defaultChannel = "nixpkgs";

    settings = {
      basic.time.timeZone = "Europe/Belgrade";

      extra.stylix-host.base-settings = {
        theme = "catppuccin-mocha";
        icons = {
          package = pkgs: pkgs.numix-icon-theme;
          dark = "Numix";
          light = "Numix";
        };
      };

      extra.performance.cachyos-kernel = {
        variant = "bore";
        lto = true;
        uarch = "zen4";
      };

      core = {
        disks = {
          disko-collector = {
            devicePath = "/dev/disk/by-id/nvme-INTEL_SSDPEKNW512G8H_PHNH207409VP512A";
            # Installed before labels had the host's name in them.
            diskName = "main";
          };
          swap.size = "16G";
        };

        display-managers.ly.batteryID = "BAT0";

        boot.limine.wallpapers = [
          {
            url = "https://images4.alphacoders.com/792/thumb-1920-792019.png";
            hash = "sha256-UkeEBzNOGx4pRPtxgxcyl9jiEqV7aHWZs1Q8uuBL/KE=";
          }
        ];

        hardware.nvidia = {
          primeMode = "offload";
          package = "latest";
        };

        impermanence = {
          persistenceDir = "/persist";
          btrfs.disk-partition = "/dev/disk/by-id/nvme-INTEL_SSDPEKNW512G8H_PHNH207409VP512A-part2";
        };
      };

      security.sops-host = {
        ageKeyFile = "/etc/key.txt";
        publicKey = "age15ys4wwjv3rnv7zhh30l0j5e8wrw9dc8vz53r4hhglqkztfzvcycsxxwsew";
      };
    };
  };
}
