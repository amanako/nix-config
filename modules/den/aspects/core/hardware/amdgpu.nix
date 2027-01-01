{amanako, ...}: {
  den.aspects.core.hardware.amdgpu = {
    description = ''
      AMD GPUs: loads the driver early in boot, and adds 32-bit graphics libraries
      and LACT for monitoring and tuning.
    '';

    hostConflicts.warnings = [
      (amanako.lib.missingGpuWarning {
        aspect = "core.hardware.amdgpu";
        manufacturer = "amd";
      })
    ];

    nixos = {pkgs, ...}: {
      environment.systemPackages = [
        pkgs.lact
      ];
      systemd.packages = [pkgs.lact];
      systemd.services.lactd.wantedBy = ["multi-user.target"];
      services.lact.enable = true;

      hardware = {
        graphics = {
          enable = true;
          enable32Bit = true;
        };

        amdgpu = {
          initrd.enable = true;
        };

        firmware = [
          pkgs.linux-firmware
        ];
      };
    };
  };
}
