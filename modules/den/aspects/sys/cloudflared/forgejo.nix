{
  amanako,
  den,
  ...
}: {
  den.aspects.sys.cloudflared.forgejo = {
    description = "Expose forgejo instance on cloudflare tunnels.";

    includes = [
      den.aspects.sys.cloudflared
      den.aspects.sys.forgejo
    ];

    hostSettings = {lib, ...}: {
      domain = lib.mkOption {
        type = lib.types.str;
        example = "git.example.com";
        description = "Full domain name of the instance for cloudflare tunnel ingress.";
      };
    };

    nixos = {host, ...}: let
      cfg = host.settings.sys.cloudflared;
      forgejoCfg = cfg.forgejo;
      listener = amanako.lib.connectTo (amanako.lib.listenerOf host.settings.sys.forgejo);
    in {
      services.forgejo.settings = {
        server = {
          inherit (forgejoCfg) domain;
          ROOT_URL = "https://${forgejoCfg.domain}/";
        };
      };

      services.cloudflared.tunnels.${cfg.tunnelID}.ingress = {
        "${forgejoCfg.domain}" = "http://${amanako.lib.listenHostPort listener}";
      };
    };
  };
}
