{
  den,
  inputs,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  # The link is derived from `subnet`: the host takes `.1`, the device `.2`.
  link = cfg: let
    cidr = lib.splitString "/" cfg.subnet;
    netPrefix =
      lib.head cidr
      |> lib.splitString "."
      |> lib.take 3
      |> lib.concatStringsSep ".";
  in {
    inherit (cfg) hostMac;
    hostAddress = "${netPrefix}.1";
    deviceAddress = "${netPrefix}.2";
    prefixLength = lib.toInt (lib.elemAt cidr 1);
  };
in {
  den.aspects.core.hardware.raspberry-pi.usb-gadget-ether-device = {
    description = ''
      Device (client) side of a USB gadget Ethernet tether. Loads the
      Raspberry Pi USB gadget (`g_ether`, via `nixos-raspberrypi`'s
      `usb-gadget-ethernet` module) with pinned MACs and a static address so
      the paired `core.hardware.usb-gadget-ether-host` can reliably recognise
      and route to it. The host side reads this aspect's settings through the
      `usbTethers` quirk, so they are set here only. A high-metric default route via the host keeps the
      device online over the tether when it has no other uplink.

      Include this aspect to opt in; remove it to opt out.
    '';

    # The gadget module and its options are the board's, which `common` imports.
    includes = [
      den.aspects.core.hardware.raspberry-pi.common
    ];

    hostSettings = {
      hostMac = mkOption {
        type = types.str;
        default = "02:aa:aa:aa:aa:01";
        description = ''
          MAC the device advertises to the host (`g_ether`'s `host_addr`).
          The paired `core.hardware.usb-gadget-ether-host` matches its
          interface by it.
        '';
      };

      deviceMac = mkOption {
        type = types.str;
        default = "02:aa:aa:aa:aa:02";
        description = ''
          Locally administered MAC of the device's own USB interface
          (`g_ether`'s `dev_addr`).
        '';
      };

      subnet = mkOption {
        type = types.str;
        default = "10.0.0.0/24";
        example = "10.55.0.0/24";
        description = ''
          Private IPv4 subnet for the tether link. The device takes the `.2`
          address and the paired `core.hardware.usb-gadget-ether-host` the
          `.1` address.
        '';
      };
    };

    usbTethers = {host, ...}:
      link host.settings.core.hardware.raspberry-pi.usb-gadget-ether-device;

    sshPeers = {host, ...}: {
      alias = "${host.name}-usb";
      address = (link host.settings.core.hardware.raspberry-pi.usb-gadget-ether-device).deviceAddress;
    };

    nixos = {host, ...}: let
      cfg = host.settings.core.hardware.raspberry-pi.usb-gadget-ether-device;
      inherit (link cfg) hostAddress deviceAddress prefixLength;
    in {
      imports = [
        inputs.nixos-raspberrypi.nixosModules.${host.settings.core.hardware.raspberry-pi.board}.usb-gadget-ethernet
      ];

      # Pin the gadget MACs: `g_ether` randomises `host_addr`/`dev_addr` on
      # every boot otherwise, which breaks the host-side systemd `.link`
      # rename (matched on `hostMac`) and therefore the shared/NAT profile.
      boot.extraModprobeConfig = ''
        options g_ether host_addr=${cfg.hostMac} dev_addr=${cfg.deviceMac}
      '';

      networking.interfaces.usb0.ipv4.addresses = [
        {
          address = deviceAddress;
          inherit prefixLength;
        }
      ];

      # The paired host shares its internet over this link. Keep the route as
      # a low-priority fallback so a wired/wireless uplink (if present) wins.
      networking.interfaces.usb0.ipv4.routes = [
        {
          address = "0.0.0.0";
          prefixLength = 0;
          via = hostAddress;
          options.metric = "2000";
        }
      ];
    };
  };
}
