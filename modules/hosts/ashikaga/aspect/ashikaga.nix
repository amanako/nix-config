{den, ...}: {
  den.aspects.ashikaga = {
    includes = [
      den.aspects.ashikaga._
      den.aspects.core.impermanence
      den.aspects.core.impermanence.btrfs.prune-old-roots
      den.aspects.core.power-management.power-daemon

      den.aspects.security.ssh
      den.aspects.security.sops-host
      den.aspects.security.tailscale
      den.aspects.security.tailscale.authkey-sops

      den.aspects.core.display-managers.ly
      den.aspects.core.boot.limine
      den.aspects.core.nix.common

      den.aspects.core.power-management.thermald
      den.aspects.core.nix.nh

      den.aspects.extra.stylix-host

      den.aspects.sys.prometheus.node-exporter
    ];

    nixos.boot = {
      loader.limine.style.wallpaperStyle = "centered";
      blacklistedKernelModules = [
        "hp_bioscfg"
        "acpi_tad"
      ];
      kernelParams = ["nowatchdog"];
    };

    provides.to-users = {user, ...}: {
      nixos = {host, ...}: {
        sops.secrets.user-password = let
          cfg = host.settings.security.sops-host;
        in {
          neededForUsers = true;
          key = user.userName;
          sopsFile = cfg.secretsDir + "/user-password.yaml";
        };
      };

      user = {config, ...}: {
        hashedPasswordFile = config.sops.secrets.user-password.path;
      };
    };
  };
}
