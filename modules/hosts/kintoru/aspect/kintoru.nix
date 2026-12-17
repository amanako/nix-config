{den, ...}: {
  den.aspects.kintoru = {
    description = "Raspberry Pi 4 model B, 4GB RAM.";

    includes = [
      den.aspects.kintoru._
      den.aspects.core.hardware.raspberry-pi.common
      den.aspects.core.hardware.usb-gadget-ether-device

      den.aspects.core.disks.disko-btrfs-rpi
      den.aspects.core.impermanence.btrfs

      den.aspects.core.nix.common
      den.aspects.core.nix.lix

      den.aspects.security.ssh
      den.aspects.security.tailscale
      den.aspects.security.tailscale.authkey-sops
      den.aspects.security.pi-hole-dhcp

      den.aspects.sys.prometheus
      den.aspects.sys.prometheus.node-exporter
      den.aspects.sys.cloudflared.forgejo

      den.aspects.sys.tailscale-exposure.calibre-web
      den.aspects.sys.tailscale-exposure.grafana
      den.aspects.sys.tailscale-exposure.harmonia
      den.aspects.sys.tailscale-exposure.pi-hole
      den.aspects.sys.tailscale-exposure.syncthing
    ];

    packageChannels.forgejo = "nixpkgs";

    # end0 gets Pi-hole's static address below.
    sshPeers = {host, ...}: {
      alias = "${host.name}-eth";
      inherit (host.settings.security.pi-hole-dhcp) address;
    };

    nixos = {
      host,
      pkgs,
      ...
    }: let
      cfg = host.settings.security.pi-hole-dhcp;
    in {
      environment.systemPackages = with pkgs; [
        pup
        jq
      ];
      networking.dhcpcd.extraConfig = ''
        interface end0
        static ip_address=${cfg.address}/24
        static routers=${cfg.router}
        static domain_name_servers=127.0.0.1
      '';
    };
  };
}
