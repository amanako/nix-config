{den, ...}: {
  # Every tether device's link, with the host that offers it, for the host side
  # of the tether. collectAll crosses system boundaries (aarch64 device,
  # x86_64 host).
  den.policies.collect-usb-tethers = {host, ...}: let
    inherit (den.lib.policy) pipe;
  in [
    (
      pipe.from "usbTethers"
      [
        (pipe.collectAll ({host, ...}: true))
        pipe.withProvenance
      ]
    )
  ];
}
