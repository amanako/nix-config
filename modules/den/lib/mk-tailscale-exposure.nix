{
  den,
  lib,
  amanako,
  ...
}: {
  amanako.lib = {
    mkTailscaleServeAspect = args: amanako.lib.mkTailscaleExposureAspect (args // {mode = "serve";});
    mkTailscaleFunnelAspect = args: amanako.lib.mkTailscaleExposureAspect (args // {mode = "funnel";});

    # `https://<domain>[:<port>]/` of the exposure `name` on `host`. Every
    # exposure on a host is served at the host's MagicDNS name.
    tailscaleExposureUrl = {
      host,
      name,
      port,
    }: let
      domain = amanako.lib.tailscaleExposureDomain {inherit host name;};
    in "https://${domain}${lib.optionalString (port != 443) ":${toString port}"}/";

    # Only read when an exposure needs it, so it fails there and not elsewhere.
    tailscaleExposureDomain = {
      host,
      name,
    }:
      host.settings.security.tailscale.domain
      |> lib.defaultTo (throw ''
        sys.tailscale-exposure.${name}: ${host.name} needs its tailnet
        domain. Set `security.tailscale.tailnet` (the tailnet's DNS name,
        such as tail000000.ts.net) on it.
      '');

    mkTailscaleExposureAspect = {
      name,
      serviceName ? null,
      description ? "Expose ${name} via the tailnet with Tailscale ${mode}.",
      mode ? "serve",
      includes ? [],
      hostSettings ? {},
      hostConflicts ? {},
      outwardPort ? null,
      outwardPortDescription ? null,
      proto ? "https",
      listener ? null,
      localPort ? null,
      localProto ? "http",
      localHost ? "127.0.0.1",
      target ? null,
      endpoint ? null,
      timeout ? "30s",
      extraNixos ? _: {},
    }: let
      inherit
        (lib)
        mkOption
        types
        ;

      aspectPathPrefix = ["sys" "tailscale-exposure"];
      funnelPorts = [443 8443 10000];

      aspectPath = aspectPathPrefix ++ [name];
      owner = lib.concatStringsSep "." aspectPath;

      resolveCfg = host: lib.getAttrFromPath aspectPath host.settings;

      # `address:port`, bracketing an IPv6 address.
      hostPort = address: port:
        if lib.hasInfix ":" address
        then "[${address}]:${toString port}"
        else "${address}:${toString port}";

      resolveArg = value: args:
        if builtins.isFunction value
        then value args
        else value;

      resolvedPortDescription =
        if outwardPortDescription != null
        then outwardPortDescription
        else "Tailnet port to expose ${name} on via Tailscale ${mode}.";

      autoHostSettings =
        {
          mode = mkOption {
            type = types.enum ["serve" "funnel"];
            default = mode;
            description = ''
              Whether to expose ${name} to the tailnet only (`serve`) or publicly
              (`funnel`). Funnel only supports ports 443, 8443 and 10000.
            '';
          };
        }
        // lib.optionalAttrs (outwardPort != null) {
          outwardPort = mkOption {
            type = types.port;
            default = outwardPort;
            description = resolvedPortDescription;
          };
        };

      mergedHostSettings =
        if builtins.isFunction hostSettings
        then args: autoHostSettings // hostSettings args
        else autoHostSettings // hostSettings;

      resolveEndpoint = {
        host,
        config,
        cfg,
      }: let
        args = {inherit host config cfg;};
        resolvedListener =
          if listener != null
          then resolveArg listener args
          else null;
        resolvedLocalPort =
          if resolvedListener != null
          then resolvedListener.port
          else if localPort != null
          then resolveArg localPort args
          else null;
        resolvedLocalHost =
          if resolvedListener != null
          then amanako.lib.connectAddress resolvedListener
          else resolveArg localHost args;
        resolvedTarget =
          if target != null
          then resolveArg target args
          else if resolvedLocalPort != null
          then "${localProto}://${hostPort resolvedLocalHost resolvedLocalPort}"
          else null;
        resolvedPort =
          if outwardPort != null
          then cfg.outwardPort
          else null;
        base =
          if endpoint != null
          then resolveArg endpoint args
          else {
            inherit proto;
            port = resolvedPort;
            target = resolvedTarget;
          };
      in
        base
        // {
          proto = base.proto or proto;
        };
    in {
      inherit description hostConflicts;
      includes = [den.aspects.security.tailscale] ++ includes;
      hostSettings = mergedHostSettings;

      ports = {host, ...}: let
        cfg = resolveCfg host;
        quirkPort =
          if outwardPort != null
          then cfg.outwardPort
          else if endpoint != null && !builtins.isFunction endpoint
          then endpoint.port or null
          else null;
        quirkProto =
          if endpoint != null && !builtins.isFunction endpoint
          then endpoint.proto or proto
          else proto;
        service =
          if serviceName != null
          then serviceName
          else "tailscale-${cfg.mode}-${name}";
      in
        # Every protocol Tailscale Serve and Funnel offer runs over TCP. The
        # target isn't claimed: the service claims its own listener.
        lib.optional (quirkPort != null) {
          port = quirkPort;
          scope = "tailnet";
          inherit owner;
          description = "Tailscale ${cfg.mode} over ${quirkProto} (${service})";
        };

      nixos = {
        host,
        config,
        ...
      }: let
        cfg = resolveCfg host;
        ep = resolveEndpoint {inherit host config cfg;};
        service =
          if serviceName != null
          then serviceName
          else "tailscale-${cfg.mode}-${name}";
        modeLabel =
          if cfg.mode == "funnel"
          then "Funnel"
          else "Serve";
        ts = lib.getExe' config.services.tailscale.package "tailscale";

        # Tailscale SSH answers on port 22 of the tailnet address without
        # opening it, so it can't be a `ports` claim: that would clash with
        # OpenSSH, which works next to it.
        tailscaleSsh = lib.elem "--ssh" (config.services.tailscale.extraSetFlags ++ config.services.tailscale.extraUpFlags);

        domain = amanako.lib.tailscaleExposureDomain {inherit host name;};
        url = amanako.lib.tailscaleExposureUrl {
          inherit host name;
          inherit (ep) port;
        };
      in
        lib.mkMerge [
          {
            assertions =
              lib.optionals (cfg.mode == "funnel" && !builtins.elem ep.port funnelPorts) [
                {
                  assertion = false;
                  message = ''
                    Tailscale Funnel only listens on ports 443, 8443 and 10000;
                    ${name} requested ${toString ep.port}.
                  '';
                }
              ]
              ++ lib.optional (tailscaleSsh && ep.port == 22) {
                assertion = false;
                message = ''
                  ${owner}: Tailscale SSH already answers on port 22 of ${host.name}'s
                  tailnet address. Set another `outwardPort`.
                '';
              }
              ++ lib.optional (ep.target == null) {
                assertion = false;
                message = ''
                  ${name}: set either `localPort` or `target` for the Tailscale
                  exposure to have a local destination.
                '';
              };

            systemd.services.${service} = {
              description = "Expose ${name} via Tailscale ${modeLabel}";
              after = ["tailscaled.service"];
              requires = ["tailscaled.service"];
              wantedBy = ["multi-user.target"];
              serviceConfig = {
                Type = "oneshot";
                RemainAfterExit = true;
                Restart = "on-failure";
                RestartSec = "10s";
                TimeoutStartSec = ep.timeout or timeout;
                ExecStart = "${ts} ${cfg.mode} --yes --bg --${ep.proto or proto}=${toString ep.port} ${ep.target}";
              };
            };
          }
          (resolveArg extraNixos {inherit host config cfg ep domain url;})
        ];
    };
  };
}
