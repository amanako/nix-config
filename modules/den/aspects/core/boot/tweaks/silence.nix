{
  den.aspects.core.boot.tweaks.silent = {
    nixos.boot = {
      consoleLogLevel = 3;
      kernelParams = [
        "quiet"
        "udev.log_level=3"
        "systemd.show_status=auto"
      ];
    };
  };
}
