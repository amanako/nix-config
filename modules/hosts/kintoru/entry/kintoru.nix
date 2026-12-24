{
  den.hosts.aarch64-linux.kintoru = {
    defaultChannel = "nixpkgs-stable";

    settings = {
      basic.time.timeZone = "Europe/Belgrade";

      core = {
        disks = {
          disko-collector.devicePath = "/dev/disk/by-path/pci-0000:05:00.3-usb-0:1:1.0-scsi-0:0:0:0";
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
        grafana.domain = "kintoru.tail729600.ts.net";
        cloudflared = {
          tunnelID = "f68cd38f-b940-4d57-99e3-8cf49f821496";
          forgejo.domain = "git.karatabi.org";
        };

        forgejo = {
          user = "git";
          useLtsPackage = false;
        };

        book-library.path = "/srv/library";

        harmonia.publicKey = "amanako-self:Wohj/CUvvZZbmUXYuFEeT+Sjnpk/1BolmF6Y3IgykyA=";

        tailscale-exposure = {
          #forgejo.domain = "kintoru.tail729600.ts.net";
          pi-hole.domain = "kintoru.tail729600.ts.net";
        };
      };

      security = {
        pi-hole = {
          listeningMode = "ALL";
          blocklists = [
            "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.plus.txt"
            "https://big.oisd.nl"
          ];
        };
        pi-hole-dhcp = {
          dhcpStart = "192.168.100.100";
          dhcpEnd = "192.168.100.200";
        };

        tailscale.advertiseRoutes = ["192.168.100.0/24"];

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
