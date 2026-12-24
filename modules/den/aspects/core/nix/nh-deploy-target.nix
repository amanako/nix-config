{
  amanako,
  den,
  ...
}: {
  den.aspects.core.nix.nh.deploy-target = {
    description = ''
      Lets `nh os` deploy to this host from another one (`--target-host`, e.g.
      `just rb <ssh-destination> <builder>`) with `--diff always`: nh snapshots the
      target's current system with `dix` on the target, which needs
      dix >= 3.0.0 there. The host doesn't need nh itself, so this doesn't
      include `core.nix.nh`.

      dix comes from the `nixpkgs` channel, as `nixpkgs-stable`'s is older. The
      first deploy, before dix is on the host, needs `--diff auto` (or `never`).

      On a host with `security.tailscale`, a switch doesn't restart `tailscaled`:
      that would cut the deploy's own connection when it runs over the tailnet
      (Tailscale SSH, sshd at the tailnet address, or a subnet route the host
      advertises). A new `tailscaled` starts on the next boot or restart.
    '';

    packageChannels.dix = "nixpkgs";

    nixos = {
      host,
      lib,
      pkgs,
      ...
    }: {
      environment.systemPackages = [pkgs.dix];

      # nh's remote switch writes the boot entry only after activation succeeds,
      # and a session lost to the restart fails the user-unit reload (exit 4).
      systemd.services.tailscaled = lib.mkIf (amanako.lib.includesAspect {inherit host;} den.aspects.security.tailscale) {
        restartIfChanged = false;
      };
    };
  };
}
