{
  den,
  lib,
  ...
}: let
  # systemd >= 261 `udevadm settle` pings the systemd service manager over
  # varlink; disko's image builder VM runs a plain build script as PID 1, so
  # that ping times out and `set -e` aborts the build before anything is
  # formatted. The daemonized systemd-udevd still processes the triggered
  # uevents (and the kernel-provided partition nodes appear via devtmpfs
  # regardless), so a short best-effort settle suffices.
  #
  # Overriding `systemdMinimal` itself changes the hash of every package in the
  # builder closure that depends on it, forcing a from-source rebuild of ~90
  # packages and defeating the binary cache. Instead, prepend a tiny `udevadm`
  # shim to the builder VM's PATH: it only intercepts `settle` and delegates
  # everything else to the pristine `udevadm`.
  overlay = final: prev: let
    settleNoopUdevadm = prev.writeShellScriptBin "udevadm" ''
      if [ "$1" = "settle" ]; then
        shift
        ${prev.systemdMinimal}/bin/udevadm settle --timeout=5 2>/dev/null || true
        exit 0
      fi
      exec ${prev.systemdMinimal}/bin/udevadm "$@"
    '';
  in {
    # Disko looks at the arguments to tell how this nixpkgs takes the kernel.
    vmTools = lib.makeOverridable (lib.setFunctionArgs (args: let
      baseVmTools = prev.vmTools.override args;
    in
      baseVmTools
      // {
        runInLinuxVM = drv:
          baseVmTools.runInLinuxVM (drv.overrideAttrs (old: {
            buildInputs = [settleNoopUdevadm] ++ (old.buildInputs or []);
          }));
      }) (lib.functionArgs prev.vmTools.override)) {};
  };
in {
  den.aspects.core.disks.image-builder = {
    partOf = den.aspects.core.disks.disko;

    description = ''
      Makes disko's image builder work on current nixpkgs.

      The fix is scoped to the builder itself: a small `udevadm` shim is
      prepended to the builder VM's PATH so that `udevadm settle` is non-fatal
      in the manager-less image VM. The host's own systemd/udev are untouched,
      and the builder closure stays a binary cache hit. The VM runs the generic
      kernel, whatever the host uses.
    '';

    nixos = {pkgs, ...}: let
      # The builder VM runs on the build platform. For a cross host (e.g. the
      # Raspberry Pi) use the build platform's packages so the VM boots natively
      # and only the target arch is emulated via binfmt.
      base =
        if pkgs.stdenv.hostPlatform == pkgs.stdenv.buildPlatform
        then pkgs
        else pkgs.buildPackages;
    in {
      disko = {
        # The default of 1024 MiB is little for copying a whole system.
        memSize = lib.mkDefault 4096;

        imageBuilder = {
          pkgs = lib.mkDefault (base.extend overlay);
          # The host's own kernel may not boot in the VM: that of a Raspberry Pi
          # lacks modules its initrd needs (notably `pci_host_generic`). The generic
          # one is also in the binary cache.
          kernelPackages = lib.mkDefault pkgs.buildPackages.linuxPackages;
        };
      };
    };
  };
}
