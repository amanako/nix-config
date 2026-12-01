lib: let
  inherit
    (lib)
    mkOption
    types
    ;

  aspectPathPrefix = ["sys" "tailscale-serve"];
  funnelPorts = [443 8443 10000];
in
  {
    name,
    serviceName ? "tailscale-${mode}-${name}",
    description,
    mode ? "serve",
    includes ? [],
    hostSettings ? {},
    hostConflicts ? {},
    port ? null,
    portDescription ? "Tailnet port to expose ${name} on via Tailscale ${mode}.",
    proto ? "https",
    localPort ? null,
    localProto ? "http",
    localHost ? "127.0.0.1",
    target ? null,
    endpoint ? null,
    timeout ? "30s",
    openFirewall ? false,
    extraNixos ? _: {},
  }: let
    aspectPath = aspectPathPrefix ++ [name];
    modeLabel =
      if mode == "funnel"
      then "Funnel"
      else "Serve";

    autoHostSettings = lib.optionalAttrs (port != null) {
      port = mkOption {
        type = types.port;
        default = port;
        description = portDescription;
      };
    };

    mergedHostSettings =
      if builtins.isFunction hostSettings
      then args: autoHostSettings // hostSettings args
      else autoHostSettings // hostSettings;

    resolveCfg = host: lib.getAttrFromPath aspectPath host.settings;

    resolveArg = value: args:
      if builtins.isFunction value
      then value args
      else value;

    resolveEndpoint = {
      host,
      config,
      cfg,
    }: let
      args = {inherit host config cfg;};
      resolvedLocalPort =
        if localPort != null
        then resolveArg localPort args
        else null;
      resolvedTarget =
        if target != null
        then resolveArg target args
        else if resolvedLocalPort != null
        then "${localProto}://${localHost}:${toString resolvedLocalPort}"
        else null;
      resolvedPort =
        if port != null
        then cfg.port
        else port;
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
    hostSettings = mergedHostSettings;
    inherit includes;

    tailscaleExposure = {host, ...}: let
      cfg = resolveCfg host;
      quirkPort =
        if port != null
        then cfg.port
        else if endpoint != null && !builtins.isFunction endpoint
        then endpoint.port or null
        else null;
      quirkProto =
        if endpoint != null && !builtins.isFunction endpoint
        then endpoint.proto or proto
        else proto;
    in
      lib.optional (quirkPort != null) {
        port = quirkPort;
        proto = quirkProto;
        service = serviceName;
        inherit aspectPath mode;
      };

    nixos = {
      host,
      config,
      ...
    }: let
      cfg = resolveCfg host;
      ep = resolveEndpoint {inherit host config cfg;};
      ts = lib.getExe' config.services.tailscale.package "tailscale";
    in
      lib.mkMerge [
        {
          assertions =
            lib.optionals (mode == "funnel" && !builtins.elem ep.port funnelPorts) [
              {
                assertion = false;
                message = ''
                  Tailscale Funnel only listens on ports 443, 8443 and 10000;
                  ${name} requested ${toString ep.port}.
                '';
              }
            ]
            ++ lib.optional (ep.target == null) {
              assertion = false;
              message = ''
                ${name}: set either `localPort` or `target` for the Tailscale
                exposure to have a local destination.
              '';
            };

          systemd.services.${serviceName} = {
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
              ExecStart = "${ts} ${mode} --yes --bg --${ep.proto or proto}=${toString ep.port} ${ep.target}";
            };
          };
          networking.firewall.interfaces.tailscale0.allowedTCPPorts =
            lib.mkIf openFirewall [ep.port];
        }
        (extraNixos {inherit host config cfg ep;})
      ];
  }
