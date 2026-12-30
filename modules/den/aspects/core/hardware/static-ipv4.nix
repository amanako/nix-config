{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.core.hardware.static-ipv4 = {
    description = ''
      Give one interface a static IPv4 address through dhcpcd, and publish it
      as this host's `<host>-lan` SSH alias for users including
      `security.ssh.with-peers`. Aspects that need the host's address (e.g.
      `security.pi-hole-dhcp`) read it from here.
    '';

    hostSettings = {
      interface = mkOption {
        type = types.str;
        example = "end0";
        description = "Interface that gets the static address.";
      };

      address = mkOption {
        type = types.str;
        example = "192.168.1.10";
        description = "Static IPv4 address of the interface.";
      };

      prefixLength = mkOption {
        type = types.ints.between 0 32;
        default = 24;
        description = "Prefix length of the interface's subnet.";
      };

      router = mkOption {
        type = types.str;
        example = "192.168.1.1";
        description = "Default gateway.";
      };

      nameservers = mkOption {
        type = types.listOf types.str;
        default = [];
        example = ["127.0.0.1"];
        description = "DNS servers the host uses. Empty leaves DNS to dhcpcd's other sources.";
      };
    };

    sshPeers = {host, ...}: {
      alias = "${host.name}-lan";
      inherit (host.settings.core.hardware.static-ipv4) address;
    };

    nixos = {
      config,
      host,
      ...
    }: let
      cfg = host.settings.core.hardware.static-ipv4;
    in {
      # `networking.dhcpcd.enable` stays true under NetworkManager, which
      # turns off `useDHCP` instead, so check that the service exists.
      assertions = [
        {
          assertion = config.systemd.services ? dhcpcd;
          message = "core.hardware.static-ipv4 configures ${cfg.interface} through dhcpcd, which does not run on this host (NetworkManager manages it?).";
        }
      ];

      networking.dhcpcd.extraConfig =
        ''
          interface ${cfg.interface}
          static ip_address=${cfg.address}/${toString cfg.prefixLength}
          static routers=${cfg.router}
        ''
        + lib.optionalString (cfg.nameservers != []) ''
          static domain_name_servers=${lib.concatStringsSep " " cfg.nameservers}
        '';
    };
  };
}
