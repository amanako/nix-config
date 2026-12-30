# What an aspect needs from the host or user including it, for
# `just check-aspects`: required settings, hardware, or the other side of a
# connection. An aspect gets the needs of everything it includes as well, so
# only the one requiring something is listed.
#
# Never add an aspect here that the listed one can't work without. It belongs
# in its `includes`, and finding that out is what the check is for.
#
# Same keys as a probe (probes.nix), and `system` for one that isn't
# x86_64-linux and `den` for more of the fleet, such as another host.
{den, ...}: let
  # A secret only has to look encrypted for the entity's key.
  secret = name: key:
    builtins.toFile name ''
      ${key}: probe
      sops: age1probe
    '';

  tailnet = "tail000000.ts.net";

  resticServer = {
    den = {
      hosts.x86_64-linux.probe-server.settings.sys.restic.server = {
        listenAddress = "0.0.0.0";
        endpoint = "http://backup.example.org:8200/";
      };
      aspects.probe-server.includes = [den.aspects.sys.restic.server];
    };

    hostSettings.sys.restic.client = {
      server = "probe-server";
      serverPasswordHash = "$2b$05$abcdefghijklmnopqrstuuABCDEFGHIJKLMNOPQRSTUVWXYZ01234";
      serverPasswordFile = "/probe/password";
      repositoryPasswordFile = "/probe/password";
    };
  };
in
  {
    # The filesystem it resets.
    "core.impermanence" = {
      host = [
        den.aspects.core.impermanence.btrfs
        den.aspects.core.disks.root-btrfs
      ];
      hostSettings.core = {
        disks.disko.devicePath = "/dev/probe";
        impermanence.btrfs.disk-partition = "/dev/probe2";
      };
    };

    # A partition to encrypt.
    "core.disks.luks" = {
      host = [den.aspects.core.disks.root-btrfs];
      hostSettings.core.disks.disko.devicePath = "/dev/probe";
    };

    # A desktop, which comes with a portal.
    "core.flatpaks".host = [
      {
        nixos = {pkgs, ...}: {
          xdg.portal = {
            enable = true;
            extraPortals = [pkgs.xdg-desktop-portal-gtk];
            config.common.default = "gtk";
          };
        };
      }
    ];

    "core.hardware.facter.modules".hostSettings.core.hardware.facter.reportPath = ../../assets/hosts/kusunoki/facter.json;

    "core.hardware.raspberry-pi" = {
      system = "aarch64-linux";
      hostSettings.core.hardware.raspberry-pi.board = "raspberry-pi-4";
    };

    "core.hardware.raspberry-pi.disko-btrfs".hostSettings.core.disks.disko.devicePath = "/dev/probe";

    "core.hardware.static-ipv4".hostSettings.core.hardware.static-ipv4 = {
      interface = "eth0";
      address = "192.0.2.10";
      router = "192.0.2.1";
    };

    # Users follow the host's theme. This one's host has none.
    "extra.stylix".userSettings.extra.stylix.base-settings.theme = "catppuccin-mocha";

    "security.pi-hole-dhcp".hostSettings.security.pi-hole-dhcp = {
      dhcpStart = "192.0.2.100";
      dhcpEnd = "192.0.2.200";
    };

    "security.pi-hole.with-password".hostSettings.security.pi-hole.with-password.passwordFile = "/probe/password";

    "security.sops" = {
      hostSettings.security.sops = {
        publicKey = "age1probe";
        ageKeyFile = "/probe/key.txt";
      };
      userSettings.security.sops.ageKeyFile = "key.txt";
      userEntry.sops.agePublicKey = "age1probe";
    };

    "security.tailscale.authkey-sops".hostSettings.security.tailscale.authkey-sops.authKey.sopsFile = secret "authkey.yaml" "key";

    # A user syncing with it, and the server for that user.
    "sys.anki-sync-server" = {
      hostSettings.sys.anki-sync-server = {
        endpoint = "https://anki.example.org/";
        passwordFiles.probe = "/probe/password";
      };
      user = [den.aspects.utilities.anki.fleet-sync];
      userSettings.utilities.anki.fleet-sync = {
        server = "probe-alone";
        syncKeyFile = "/probe/key";
      };
    };
    "utilities.anki.fleet-sync" = {
      host = [den.aspects.sys.anki-sync-server];
      hostSettings.sys.anki-sync-server = {
        endpoint = "https://anki.example.org/";
        passwordFiles.probe = "/probe/password";
      };
      userSettings.utilities.anki.fleet-sync = {
        server = "probe-alone";
        syncKeyFile = "/probe/key";
      };
    };

    "sys.book-library".hostSettings.sys.book-library.path = "/probe/library";

    "sys.cloudflared".hostSettings.sys.cloudflared = {
      tunnelID = "probe";
      credentialsFile = "/probe/tunnel.json";
    };
    "sys.cloudflared.forgejo".hostSettings.sys.cloudflared.forgejo.domain = "git.example.org";

    "sys.forgejo".hostSettings.sys.forgejo.user = "git";

    "sys.grafana".hostSettings.sys.grafana = {
      adminPasswordFile = "/probe/password";
      secretKeyFile = "/probe/key";
    };

    "sys.harmonia".hostSettings.sys.harmonia = {
      publicKey = "probe:key";
      signingKeyFile = "/probe/signing-key";
    };

    "sys.restic.client" = resticServer;
    "sys.restic.client.with-btrfs-snapshots" = {
      host = [den.aspects.core.disks.root-btrfs];
      hostSettings = {
        core.disks.disko.devicePath = "/dev/probe";
        sys.restic.client.with-btrfs-snapshots.subvolumes = ["/"];
      };
    };
    # Sent to users by the client on their host.
    "sys.restic.client.user-excludes" = resticServer // {host = [den.aspects.sys.restic.client];};

    "ui.bars.waybar".userSettings.ui.bars.waybar.location = "London, UK";

    "utilities.anki.web-sync".userSettings.utilities.anki.web-sync.syncKeyFile = "/probe/key";
  }
  // (
    ["anki-sync-server" "calibre-web" "forgejo" "forgejo-ssh" "grafana" "harmonia" "pi-hole" "restic-server" "syncthing"]
    |> map (service: {
      name = "sys.tailscale-exposure.${service}";
      value.hostSettings.security.tailscale.tailnet = tailnet;
    })
    |> builtins.listToAttrs
  )
