{
  amanako,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.sys.harmonia = {
    description = ''
      Serve this host's /nix/store as a signed Harmonia binary cache. Make it
      reachable either over the tailnet with `sys.tailscale-exposure.harmonia`
      or at a URL of your own with `endpoint` (e.g. a public domain); hosts
      including `core.nix.fleet-caches` then substitute from it.

      Clients trust the cache through its signing key (`publicKey`), not its
      transport: every narinfo is checked against the key, so plain HTTP keeps
      integrity. HTTPS (or the tailnet's WireGuard) adds privacy only.
    '';

    hostSecrets.signingKey = {
      name = "harmonia-key";
      file = "harmonia.yaml";
      key = "key";
      description = "Private key the cache signs store paths with.";
      nixos = {path, ...}: {services.harmonia.cache.signKeyPaths = [path];};
    };

    hostSettings = {host, ...}:
      amanako.lib.listenOptions {
        name = "Harmonia";
        port = 5000;
      }
      // {
        endpoint = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "https://cache.example.org";
          description = ''
            Base URL at which other hosts reach the cache, such as a public
            domain. Takes precedence over the tailnet. Leave unset to derive it
            from `sys.tailscale-exposure.harmonia`, when included, as
            `http://<host>:<outwardPort>` (a MagicDNS name). Without either, the cache
            is not offered to other hosts.
          '';
        };

        publicKey = mkOption {
          type = types.strMatching "[^:]+:.+";
          example = "host-1:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
          description = ''
            Public half of `signingKey`, which other hosts trust. Print it with `nix key convert-secret-to-public`.
          '';
        };

        message = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "Nix cache reachable over the tailnet.";
          description = ''
            Value served by the cache's `/nix-cache-info` endpoint for its
            `StoreDir` message field.
          '';
        };

        priority = mkOption {
          type = types.int;
          default = 5;
          description = ''
            Substituter priority. Lower wins: cache.nixos.org advertises 40 and
            Cachix caches 10, so 5 makes this cache preferred while a miss
            still falls through to the others.
          '';
        };
      }
      // lib.optionalAttrs (host.defaultChannel == "nixpkgs") {
        gc = {
          enable = mkOption {
            type = types.bool;
            default = true;
            description = ''
              Run harmonia-gc automatically to keep the cache from filling the
              store's filesystem. This only prunes store paths that no longer have
              a GC root (e.g. build dependencies pulled in for the cache), so it
              is independent of `nix.gc`.
            '';
          };

          ensureFree = mkOption {
            type = types.nullOr types.singleLineStr;
            default = null;
            example = "20G";
            description = ''
              Free space until this much is available, then stop. Accepts an
              absolute size like "20G" or a percentage like "20%". Unset means
              only the standard age/root rules apply.
            '';
          };

          deleteOlderThan = mkOption {
            type = types.nullOr types.singleLineStr;
            default = null;
            example = "30d";
            description = "Delete profile generations older than this.";
          };
        };
      };

    binaryCaches = {host, ...}: let
      cfg = host.settings.sys.harmonia;
      exposure = lib.attrByPath ["sys" "tailscale-exposure" "harmonia"] null host.settings;
      url =
        if cfg.endpoint != null
        then cfg.endpoint
        else if exposure != null
        then "http://${host.hostName}:${toString exposure.outwardPort}"
        else null;
    in
      lib.optional (url != null) {
        inherit url;
        inherit (cfg) publicKey priority;
      };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.harmonia;
        owner = "sys.harmonia";
        name = "Harmonia";
      })
    ];

    nixos = {
      config,
      host,
      ...
    }: let
      cfg = host.settings.sys.harmonia;
      listener = amanako.lib.listenerOf cfg;
    in {
      networking.firewall = amanako.lib.listenFirewall listener;

      services.harmonia =
        {
          cache = {
            enable = true;
            settings =
              {
                inherit (cfg) priority;
                bind = amanako.lib.listenHostPort listener;
              }
              // lib.optionalAttrs (cfg.message != null) {inherit (cfg) message;};
          };
        }
        // lib.optionalAttrs (config.services.harmonia ? gc) {
          gc = {
            enable = cfg.gc.enable;
            automatic = cfg.gc.enable;
            inherit (cfg.gc) ensureFree deleteOlderThan;
          };
        };
    };
  };
}
