{
  amanako,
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
  den.aspects.core.hardware.usb-gadget-ether-host = {
    description = ''
      Host (gateway) side of a USB gadget Ethernet tether
      (RNDIS/g_ether/CDC Ethernet). Shares this host's internet over the USB
      link using NetworkManager in "shared" mode (DHCP + NAT), renames the
      interface to a stable name via systemd.link, and opens the firewall for
      DHCP/DNS on that interface.

      Blacklists the generic `cdc_subset` driver, which otherwise wins the
      race for the gadget's data interface and leaves the host with a random
      MAC instead of the pinned `hostMac` (so the rename and profile never
      match).

      The link (`hostMac`, addresses) comes from the paired
      `core.hardware.raspberry-pi.usb-gadget-ether-device` host in this flake, through the
      `usbTethers` quirk, so it is configured on the device only.
    '';

    includes = [
      den.policies.collect-usb-tethers
    ];

    hostSettings = {host, ...}: {
      interfaceName = mkOption {
        type = types.str;
        default = "usbg0";
        description = "Stable interface name to assign via systemd.link.";
      };

      device = let
        devices =
          den.hosts
          |> lib.concatMapAttrs (_: hosts: hosts)
          |> lib.filterAttrs (_: other: amanako.lib.includesAspect {host = other;} den.aspects.core.hardware.raspberry-pi.usb-gadget-ether-device)
          |> lib.attrNames
          |> lib.remove host.name;
      in
        mkOption {
          type = types.nullOr (types.enum devices);
          default = null;
          example = lib.findFirst (_: true) null devices;
          description = ''
            Host in this flake whose `core.hardware.raspberry-pi.usb-gadget-ether-device`
            tether to use. `null` picks the only one there is.
          '';
        };
    };

    nixos = {
      host,
      usbTethers,
      ...
    }: let
      cfg = host.settings.core.hardware.usb-gadget-ether-host;

      offered =
        usbTethers
        |> lib.filter (tether: tether.source.host.name != host.name)
        |> map (tether: tether.value // {device = tether.source.host.name;});
      candidates =
        if cfg.device == null
        then offered
        else offered |> lib.filter (tether: tether.device == cfg.device);
      devices = offered |> map (tether: tether.device) |> lib.concatStringsSep ", ";

      tether = lib.head candidates;
      inherit (tether) hostMac deviceAddress;
      hostAddress = "${tether.hostAddress}/${toString tether.prefixLength}";
    in {
      assertions = [
        {
          assertion = lib.length candidates == 1;
          message =
            if candidates == []
            then "core.hardware.usb-gadget-ether-host: no host in this flake includes core.hardware.raspberry-pi.usb-gadget-ether-device."
            else "core.hardware.usb-gadget-ether-host: several devices offer a tether (${devices}); set `device` to pick one.";
        }
      ];

      # `g_ether` exposes an ECM configuration next to the RNDIS/CDC-subset
      # one. `cdc_subset` matches the gadget's vendor/product id (0525:a4a2)
      # and claims its data interface before `cdc_ether` can bind the control
      # interface, so `cdc_ether` fails with "Second interface unclaimable"
      # and usbnet invents a random MAC. The `.link` rename below then never
      # matches and the shared profile stays inactive. Blacklisting
      # `cdc_subset` lets `cdc_ether` bind the ECM configuration and read the
      # pinned `host_addr` from its descriptor.
      boot.blacklistedKernelModules = ["cdc_subset"];
      boot.kernelModules = ["cdc_ether"];

      systemd.network.links."10-${cfg.interfaceName}" = {
        enable = true;
        matchConfig.MACAddress = hostMac;
        linkConfig.Name = cfg.interfaceName;
      };

      networking.firewall.interfaces.${cfg.interfaceName} = {
        allowedUDPPorts = [53 67];
        allowedTCPPorts = [53];
      };

      networking.networkmanager.ensureProfiles.profiles."usb-gadget-ethernet" = {
        connection = {
          id = "USB Gadget Ethernet";
          type = "ethernet";
          uuid = "63cc5c90-ec89-4cd4-bf86-024d3679e6d5";
          autoconnect = true;
          interface-name = cfg.interfaceName;
        };
        ethernet.mac-address = hostMac;
        ipv4 = {
          address1 = hostAddress;
          method = "shared";
          "shared-dhcp-range" = "${deviceAddress},${deviceAddress}";
          "shared-dhcp-lease-time" = 3600;
        };
        ipv6.method = "disabled";
      };
    };
  };
}
