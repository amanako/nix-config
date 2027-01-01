{
  amanako,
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
in {
  den.aspects.core.hardware.facter = {
    description = ''
      Configure the host from its nixos-facter hardware report, instead of
      looking everything up by hand:

      - `basic.machine.gpus`, and `basic.machine.type` on laptops, default to
        what the report found. Values set in the host entry still win.
      - nixpkgs' `hardware.facter` modules get the report and configure
        initrd/kernel modules (disk, USB, keyboard, KVM), CPU microcode,
        firmware and similar from it.

      Generate a report with `sudo just facter <host>`.

      Two features of nixpkgs' modules defer to other aspects here:

      - DHCP is off: it sets `useDHCP` per interface, which starts dhcpcd next
        to NetworkManager.
      - Graphics (GPU drivers in the initrd, `hardware.graphics`, X's
        `modesetting` driver for AMD) runs only when the report lists a graphics
        card and no GPU aspect manages the driver, i.e. neither
        `core.hardware.amdgpu` (early KMS) nor `core.hardware.nvidia` is in
        effect. Its module list never includes nvidia's, which only exist when
        the nvidia aspect installs the driver.

      Override either on a host with `hardware.facter.detected.{dhcp,graphics}.enable`,
      or turn off all of nixpkgs' part with `hardware.facter.enable = false`.
    '';

    hostSettings = {host, ...}: {
      reportPath = let
        # From the flake root, so moving this file can't break it.
        conventional = "${inputs.self}/assets/hosts/${host.name}/facter.json";
      in
        mkOption {
          type = types.nullOr types.path;
          default =
            if builtins.pathExists conventional
            then conventional
            else null;
          defaultText = "assets/hosts/<host>/facter.json, if it exists";
          description = "nixos-facter report of this host. `null` reads no report.";
        };

      report = mkOption {
        type = types.attrsOf types.anything;
        default = let
          inherit (host.settings.core.hardware.facter) reportPath;
        in
          if reportPath == null
          then {}
          else lib.importJSON reportPath;
        defaultText = "the parsed `reportPath`, or {}";
        description = "The parsed report. Set it directly to test against a report without a file.";
      };
    };

    hostConflicts.assertions = [
      ({host, ...}: [
        {
          target = ["den.aspects.core.hardware.facter"];
          subject = ["Report missing"];
          assertion = host.settings.core.hardware.facter.report != {};
          message = {
            target,
            subject,
          }: "[${lib.concatStringsSep ", " target}]: ${lib.concatStringsSep ", " subject}: ${host.name} includes core.hardware.facter but has no facter report. Generate one with `sudo just facter ${host.name}` and `git add` it, or set core.hardware.facter.reportPath.";
        }
      ])
    ];

    nixos = {
      config,
      host,
      ...
    }: let
      inherit (host.settings.core.hardware.facter) report;

      # The GPU aspects own driver loading when included. Read only what facter
      # never writes: whether the host includes nvidia, and amdgpu's early KMS.
      # Reading `services.xserver.videoDrivers` would recurse, as facter's AMD
      # module writes it.
      gpuAspectsManageDrivers =
        amanako.lib.includesAspect {inherit host;} den.aspects.core.hardware.nvidia
        || config.hardware.amdgpu.initrd.enable;

      graphicsCards = report.hardware.graphics_card or [];
      detectGraphics = graphicsCards != [] && !gpuAspectsManageDrivers;

      # facter's own default, minus nvidia's modules (it already drops nouveau).
      graphicsModules =
        graphicsCards
        |> lib.concatMap (card: card.driver_modules or [])
        |> lib.unique
        |> lib.filter (module: module != "nouveau" && !lib.hasPrefix "nvidia" module);
    in {
      hardware.facter = {
        inherit report;
        detected = {
          dhcp.enable = lib.mkDefault false;
          graphics = {
            enable = lib.mkDefault detectGraphics;
            # A separate switch: adds X's `modesetting` driver for AMD GPUs.
            amd.enable = lib.mkDefault detectGraphics;
          };
          boot.graphics.kernelModules = lib.mkDefault graphicsModules;
        };
      };
    };
  };
}
