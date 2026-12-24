{
  den.aspects.core.nix.nh.deploy-target = {
    description = ''
      Lets `nh os` deploy to this host from another one (`--target-host`, e.g.
      `just rb <ssh-destination> <builder>`) with `--diff always`: nh snapshots the
      target's current system with `dix` on the target, which needs
      dix >= 3.0.0 there. The host doesn't need nh itself, so this doesn't
      include `core.nix.nh`.

      dix comes from the `nixpkgs` channel, as `nixpkgs-stable`'s is older. The
      first deploy, before dix is on the host, needs `--diff auto` (or `never`).
    '';

    packageChannels.dix = "nixpkgs";

    nixos = {pkgs, ...}: {
      environment.systemPackages = [pkgs.dix];
    };
  };
}
