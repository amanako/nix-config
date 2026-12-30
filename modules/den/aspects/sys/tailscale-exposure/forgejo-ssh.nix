{
  den,
  lib,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.forgejo-ssh =
    amanako.lib.mkTailscaleExposureAspect {
      name = "forgejo-ssh";
      includes = [den.aspects.sys.forgejo.with-ssh];
      # Not 22, where Tailscale SSH logs in to the host itself.
      outwardPort = 2222;
      proto = "tcp";
      localProto = "tcp";
      listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.forgejo.with-ssh;

      extraNixos = {
        host,
        cfg,
        domain,
        ep,
        ...
      }: {
        assertions = [
          {
            assertion = cfg.mode == "serve";
            message = ''
              sys.tailscale-exposure.forgejo-ssh: Tailscale Funnel can't carry plain SSH. Keep
              `mode = "serve"`; for access from the internet, set
              `settings.sys.forgejo.with-ssh.listenAddress` on ${host.name} instead.
            '';
          }
        ];

        services.forgejo.settings.server = lib.mkIf (host.settings.sys.forgejo.with-ssh.endpoint == null) {
          SSH_DOMAIN = domain;
          SSH_PORT = ep.port;
        };
      };
    }
    // {
      # A record only makes an alias, so without `alias` there is nothing to
      # publish; SSH works either way. With `endpoint`, `sys.forgejo.with-ssh`
      # publishes the alias instead.
      sshPeers = {host, ...}: let
        inherit (host.settings.sys.forgejo) user;
        ssh = host.settings.sys.forgejo.with-ssh;
      in
        lib.optional (ssh.alias != null && ssh.endpoint == null) {
          inherit (ssh) alias;
          address = amanako.lib.tailscaleExposureDomain {
            inherit host;
            name = "forgejo-ssh";
          };
          port = host.settings.sys.tailscale-exposure.forgejo-ssh.outwardPort;
          inherit user;
        };
    };
}
