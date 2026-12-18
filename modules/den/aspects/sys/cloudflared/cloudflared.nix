{lib, ...}: {
  den.aspects.sys.cloudflared = {
    description = ''
      Cloudflare tunnel daemon. Services attach to the tunnel by adding
      ingress rules to `services.cloudflared.tunnels.<tunnelID>.ingress`
      (see `sys.cloudflared.forgejo`).
    '';

    hostSecrets.credentials = {
      name = "cf-tunnel";
      file = "cf-tunnel.json";
      format = "binary";
      description = "Credentials of the tunnel, written by `cloudflared tunnel create`.";
      nixos = {
        path,
        host,
      }: {
        services.cloudflared.tunnels.${host.settings.sys.cloudflared.tunnelID}.credentialsFile = path;
      };
    };

    hostSettings.tunnelID = lib.mkOption {
      type = lib.types.str;
      example = "a92dc16g-o734-0p84-77h5-8cf49f821496";
      description = "ID of the tunnel as created by cloudflared or at dash.cloudflare.com.";
    };

    nixos = {
      host,
      pkgs,
      ...
    }: let
      cfg = host.settings.sys.cloudflared;
    in {
      # For tunnel inspection. Requires cert.pem to function, which is created by logging in, `cloudflared login`.
      environment.systemPackages = [pkgs.cloudflared];

      services.cloudflared = {
        enable = true;
        tunnels.${cfg.tunnelID}.default = lib.mkDefault "http_status:404";
      };
    };
  };
}
