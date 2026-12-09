{den, ...}: {
  den.aspects.kintoru.personal = {
    description = "Fully personal extensions to the host. Not applicable to the general audience.";

    includes = [den.aspects.sys.personal-projects.sip-crawler];

    nixos = {
      host,
      config,
      ...
    }: let
      port = "8081";
    in {
      services.caddy = {
        enable = true;
        virtualHosts.":${port}".extraConfig = ''
          bind 127.0.0.1
          root ${config.services.sip-crawler.resultFileDir}
          file_server browse
        '';
      };

      services.cloudflared = let
        cfg = host.settings.sys.cloudflared;
      in {
        tunnels.${cfg.tunnelID}.ingress = {
          "feeds.karatabi.org" = "http://127.0.0.1:${port}";
        };
      };
    };
  };
}
