{
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.security.pi-hole-dhcp = {
    description = ''
      Run Pi-hole's DHCP server so LAN clients are handed Pi-hole as their DNS
      resolver. The host's static address and the router handed to clients come
      from `core.hardware.static-ipv4`, which this includes. The upstream
      router's own DHCP server must be disabled.
    '';

    includes = [
      den.aspects.security.pi-hole
      den.aspects.core.hardware.static-ipv4
    ];

    hostSettings = {
      dhcpStart = mkOption {
        type = types.str;
        description = "First IPv4 address of the DHCP pool.";
      };
      dhcpEnd = mkOption {
        type = types.str;
        description = "Last IPv4 address of the DHCP pool.";
      };
    };

    nixos = {host, ...}: let
      cfg = host.settings.security.pi-hole-dhcp;
      inherit (host.settings.core.hardware.static-ipv4) address router;
    in {
      services.pihole-ftl = {
        openFirewallDHCP = true;
        settings = {
          dhcp = {
            active = true;
            start = cfg.dhcpStart;
            end = cfg.dhcpEnd;
            inherit router;
            rapidCommit = true;
            multiDNS = true;
          };

          dns.reply.host = {
            force4 = true;
            IPv4 = address;
          };
        };
      };
    };
  };
}
