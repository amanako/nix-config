{den, ...}: {
  den.aspects.kintoru.personal = {
    description = "Fully personal extensions to the host. Not applicable to the general audience.";

    includes = [den.aspects.sys.personal-projects.sip-crawler];

    nixos = {
      host,
      pkgs,
      config,
      ...
    }: let
      port = "8081";
    in {
      services = {
        sip-crawler.instances = {
          najnovije-vesti-feed.newsSection = 1;
          vazna-obavestenja-feed.newsSection = 2;
        };

        caddy = {
          enable = true;
          virtualHosts.":${port}".extraConfig = let
            feedRoot = pkgs.linkFarm "feed-root" [
              {
                name = "sip";
                path = config.services.sip-crawler.resultFileDir;
              }
            ];
          in ''
            bind 127.0.0.1
            header Cache-Control "max-age=600"

            root * ${feedRoot}
            file_server browse
          '';
        };

        cloudflared = let
          cfg = host.settings.sys.cloudflared;
        in {
          tunnels.${cfg.tunnelID}.ingress = {
            "feeds.karatabi.org" = "http://127.0.0.1:${port}";
          };
        };
      };
    };
  };
}
