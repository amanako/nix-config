{
  den,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.forgejo = amanako.lib.mkTailscaleExposureAspect {
    name = "forgejo";
    includes = [den.aspects.sys.forgejo];
    outwardPort = 1021;
    timeout = "60s";
    listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.forgejo;

    # Both exposures set Forgejo's DOMAIN and ROOT_URL, which can only name
    # one of them.
    hostConflicts.assertions = [
      ({host, ...}: [
        {
          target = ["sys.tailscale-exposure.forgejo"];
          subject = ["sys.cloudflared.forgejo"];
          assertion = !(amanako.lib.includesAspect {inherit host;} den.aspects.sys.cloudflared.forgejo);
          message = ''
            sys.tailscale-exposure.forgejo: ${host.name} also includes sys.cloudflared.forgejo.
            Forgejo has one domain and root URL, so expose it through only one of them.
          '';
        }
      ])
    ];

    extraNixos = {
      domain,
      url,
      ...
    }: {
      services.forgejo.settings = {
        session = {
          COOKIE_SECURE = true;
          # Avoid collision with other services running on tailscale when serving over tailsclae.
          # Not necessary when only running forgejo but harmless.
          COOKIE_NAME = "forgejo_session";
        };

        server = {
          DOMAIN = domain;
          ROOT_URL = url;
        };
      };
    };
  };
}
