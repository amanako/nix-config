{
  den,
  lib,
  ...
}: {
  den.aspects.sys.harmonia-serve = {
    description = "Expose the Harmonia binary cache over the tailnet via Tailscale Serve.";

    includes = [
      den.aspects.sys.harmonia
      den.aspects.security.tailscale
    ];

    nixos = {
      host,
      config,
      ...
    }: let
      cfg = host.settings.sys.harmonia;
    in {
      systemd.services.tailscale-serve-harmonia = {
        description = "Expose the Harmonia cache via Tailscale Serve";
        after = ["tailscaled.service"];
        requires = ["tailscaled.service"];
        wantedBy = ["multi-user.target"];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          Restart = "on-failure";
          RestartSec = "10s";
          TimeoutStartSec = "30s";
          # Raw TCP forwarder: this is *not* TLS-terminated by Serve (TLS is
          # only offered on 443/8443/10000, which are taken by Grafana and
          # Pi-hole). Harmonia is still only reachable over the tailnet, and
          # Tailscale's WireGuard encrypts it, so the substituter URL stays
          # plain http://.
          ExecStart = "${lib.getExe' config.services.tailscale.package "tailscale"} serve --yes --bg --tcp=8080 tcp://127.0.0.1:${toString cfg.port}";
        };
      };

      # Harmonia listens on [::]:port (systemd socket activation). Only expose
      # it on the tailnet, not the LAN or the world.
      networking.firewall.interfaces.tailscale0.allowedTCPPorts = [cfg.port];
    };
  };
}
