{den, ...}: {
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

      port = lib.mkOption {
        type = lib.types.port;
        default = 8003;
        example = 3000;
        description = "Local port for forgejo server to listen on.";
      };
    };

    nixos = {host, ...}: let
      cfg = host.settings.sys.cloudflared;
      forgejoCfg = cfg.forgejo;
    in {
      services.forgejo.settings = {
        server = {
          inherit (forgejoCfg) domain;
          ROOT_URL = "https://${forgejoCfg.domain}/";
          HTTP_ADDR = "127.0.0.1";
          HTTP_PORT = forgejoCfg.port;
        };
      };

      services.cloudflared.tunnels.${cfg.tunnelID}.ingress = {
        "${forgejoCfg.domain}" = "http://127.0.0.1:${toString forgejoCfg.port}";
      };
    };
  };
}
