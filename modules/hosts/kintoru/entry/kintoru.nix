{
  den.hosts.aarch64-linux.kintoru = {
    defaultChannel = "nixpkgs-stable";

    settings = {
      basic.time.timeZone = "Europe/Belgrade";

      core = {
        disks = {
          disko = {
            devicePath = "/dev/disk/by-path/pci-0000:05:00.3-usb-0:1:1.0-scsi-0:0:0:0";
            imageSize = "12G";
          };
          esp.size = "1G";
        };
        # Needed for the rolling-root service when impermanence is enabled.
        impermanence.btrfs.disk-partition = "/dev/mmcblk0p2";
        hardware = {
          deviceType = "server";
          static-ipv4 = {
            interface = "end0";
            address = "192.168.100.81";
            router = "192.168.100.1";
            # Resolve through this host's own Pi-hole.
            nameservers = ["127.0.0.1"];
          };
          raspberry-pi = {
            board = "raspberry-pi-4";
            enableVc4 = true;
          };
        };
      };

      sys = {
        cloudflared = {
          tunnelID = "f68cd38f-b940-4d57-99e3-8cf49f821496";
          forgejo.domain = "git.karatabi.org";
        };

        forgejo = {
          user = "git";
          useLtsPackage = false;
          with-ssh.alias = "forgejo";
        };

        book-library.path = "/srv/library";

        restic.client = {
          server = "kusunoki";
          # Kept out of sops: kusunoki's user can decrypt this host's secrets,
          # and the backup is on the same disk as that key.
          repositoryPasswordFile = "/var/lib/restic-client/repository-password";
          serverPasswordHash = "$2b$08$/1rGn1QfJ06NtUUUIxgnseMmzYqlHStZetKt34N.qctIPLAKINC0y";
        };

        harmonia.publicKey = "amanako-self:Wohj/CUvvZZbmUXYuFEeT+Sjnpk/1BolmF6Y3IgykyA=";

        pi-hole = {
          listeningMode = "ALL";
          blocklists = [
            "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.plus.txt"
            "https://big.oisd.nl"
          ];
          with-dhcp = {
            dhcpStart = "192.168.100.100";
            dhcpEnd = "192.168.100.200";
          };
        };
      };

      security = {
        tailscale = {
          tailnet = "tail729600.ts.net";
          advertiseRoutes = ["192.168.100.0/24"];
        };

        ssh = {
          permitRootLogin = "prohibit-password";
          rootAuthorizedKeys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIPG5huz0B9qZ1gcuvMhCrc63piDJML/Hc/STMl55GWg awaremi"
          ];
        };

        sops = {
          ageKeyFile = "/var/lib/sops-nix/key.txt";
          publicKey = "age1knphvql0ksd0kx0mcdqv7apynfuqp0uvst6ur75jww67r4mwsd2qkqwmsr";
        };
      };
    };
  };
}
