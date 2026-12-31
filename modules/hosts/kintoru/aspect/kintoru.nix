{den, ...}: {
  den.aspects.kintoru = {
    description = "Raspberry Pi 4 model B, 4GB RAM.";

    includes = [
      den.aspects.kintoru._
      den.aspects.core.hardware.raspberry-pi
      den.aspects.core.hardware.facter
      den.aspects.core.hardware.raspberry-pi.usb-gadget-ether-device

      den.aspects.core.disks.esp
      den.aspects.core.disks.root-btrfs
      den.aspects.core.disks.zram
      den.aspects.core.impermanence.btrfs
      den.aspects.core.impermanence.btrfs.prune-old-roots

      den.aspects.core.nix.common
      den.aspects.core.nix.lix
      den.aspects.core.nix.nh.deploy-target

      den.aspects.security.sops
      den.aspects.security.ssh
      den.aspects.security.tailscale
      den.aspects.security.tailscale.with-authkey
      den.aspects.core.hardware.static-ipv4
      den.aspects.sys.pi-hole.with-dhcp

      den.aspects.sys.prometheus
      den.aspects.sys.prometheus.node-exporter
      den.aspects.sys.cloudflared.forgejo
      den.aspects.sys.restic.client.with-btrfs-snapshots

      den.aspects.sys.tailscale-exposure.anki-sync-server
      den.aspects.sys.tailscale-exposure.calibre-web
      den.aspects.sys.tailscale-exposure.forgejo-ssh
      den.aspects.sys.tailscale-exposure.grafana
      den.aspects.sys.tailscale-exposure.harmonia
      den.aspects.sys.pi-hole.with-password
      den.aspects.sys.tailscale-exposure.pi-hole
      den.aspects.sys.tailscale-exposure.syncthing
    ];

    packageChannels.forgejo = "nixpkgs";

    nixos = {pkgs, ...}: {
      environment.systemPackages = with pkgs; [
        pup
        jq
      ];
    };
  };
}
