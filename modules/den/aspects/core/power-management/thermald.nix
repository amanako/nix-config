{lib, ...}: {
  den.aspects.core.power-management.thermald = {
    description = ''
      Intel's thermal daemon, which cools the CPU before the firmware has to,
      following the machine's own thermal tables. Made for Intel CPUs: a host
      whose facter report (`core.hardware.facter`) lists another one gets a
      warning, unless it sets `services.thermald.ignoreCpuidCheck`.
    '';

    hostConflicts.warnings = [
      ({
        host,
        config,
        ...
      }: let
        # Empty without a report, when the vendor is unknown.
        otherVendors =
          host.settings.core.hardware.facter.report.hardware.cpu or []
          |> map (cpu: cpu.vendor_name or null)
          |> lib.filter (vendor: vendor != null && vendor != "GenuineIntel")
          |> lib.unique;
      in
        lib.optional (otherVendors != [] && !config.services.thermald.ignoreCpuidCheck) {
          subject = ["core.power-management.thermald"];
          target = ["core.hardware.facter"];
          message = ''
            core.power-management.thermald: thermald is made for Intel CPUs, but
            the facter report of ${host.name} lists ${lib.concatStringsSep ", " otherVendors}.
            Remove the aspect, or set `services.thermald.ignoreCpuidCheck = true`
            if this is on purpose.
          '';
        })
    ];

    nixos.services.thermald.enable = true;
  };
}
