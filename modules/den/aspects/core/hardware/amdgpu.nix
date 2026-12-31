{
  den.aspects.core.hardware.amdgpu = {
    nixos = {
      host,
      pkgs,
      lib,
      ...
    }: let
      hasAmdgpu =
        host.settings.basic.machine.gpus
        |> map (gpu: gpu.manufacturer)
        |> lib.elem "amd";
    in
      lib.optionalAttrs hasAmdgpu {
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
