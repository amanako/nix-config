{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.usbTethers = "host";

  den.quirks.usbTethers = {
    description = ''
      The USB gadget Ethernet link a device offers. Published by
      `core.hardware.usb-gadget-ether-device` and collected from the whole
      fleet by `core.hardware.usb-gadget-ether-host`, so both ends of the
      tether are configured from the device's settings alone.
    '';

    type = types.submodule {
      options = {
        hostMac = mkOption {
          type = types.str;
          example = "02:aa:aa:aa:aa:01";
          description = "MAC the device advertises for the host's end (`g_ether`'s `host_addr`).";
        };

        hostAddress = mkOption {
          type = types.str;
          example = "10.0.0.1";
          description = "Address of the host's end of the link.";
        };

        deviceAddress = mkOption {
          type = types.str;
          example = "10.0.0.2";
          description = "Address of the device's end, which the host hands out over DHCP.";
        };

        prefixLength = mkOption {
          type = types.ints.between 0 32;
          example = 24;
          description = "Prefix length of the link's subnet.";
        };
      };
    };
  };
}
