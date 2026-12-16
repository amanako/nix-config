{lib, ...}: {
  den.aspects.sys.cloudflared = {
    description = ''
      Cloudflare tunnel daemon. Services attach to the tunnel by adding
      ingress rules to `services.cloudflared.tunnels.<tunnelID>.ingress`
      (see `sys.cloudflared.forgejo`).
    '';

    hostSettings = {
      tunnelID = lib.mkOption {
        type = lib.types.str;
        example = "a92dc16g-o734-0p84-77h5-8cf49f821496";
        description = "ID of the tunnel as created by cloudflared or at dash.cloudflare.com.";
      };
    };

    nixos = {
      host,
      pkgs,
      config,
      ...
    }: let
      cfg = host.settings.sys.cloudflared;
    in {
      sops.secrets.cf-tunnel = {
        sopsFile = host.settings.security.sops-host.secretsDir + "/cf-tunnel.json";
        format = "binary";
      };

      # For tunnel inspection. Requires cert.pem to function, which is created by logging in, `cloudflared login`.
      environment.systemPackages = [pkgs.cloudflared];

      services.cloudflared = {
        enable = true;
        tunnels.${cfg.tunnelID} = {
          credentialsFile = config.sops.secrets.cf-tunnel.path;
          default = lib.mkDefault "http_status:404";
        };
      };
    };
  };
}
