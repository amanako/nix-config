{
  amanako,
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.sys.forgejo.with-ssh = {
    description = ''
      Git over SSH for Forgejo, through its built-in SSH server. It has its own
      port, so the host's own SSH server isn't involved. Make it reachable with
      an exposure, or directly with `listenAddress`. See `forgejo.md`.
    '';

    includes = [den.aspects.sys.forgejo];

    # Two ports, which are often the same: `listenPort` is the one Forgejo opens
    # on this host, `endpoint.port` the one people connect to. They differ when
    # something in between, like a router, forwards one to the other.
    hostSettings = {host, ...}:
      amanako.lib.listenOptions {
        name = "Forgejo's SSH server";
        port = 2222;
      }
      // {
        endpoint = mkOption {
          type = types.nullOr (types.submodule {
            options = {
              domain = mkOption {
                type = types.str;
                example = "ssh.example.com";
                description = "Domain name or IP address.";
              };

              port = mkOption {
                type = types.port;
                default = host.settings.sys.forgejo.with-ssh.listenPort;
                defaultText = "`listenPort`";
                example = 22;
                description = ''
                  Port people connect to. Only set it if a router or proxy
                  forwards another port than `listenPort` to this host.
                '';
              };
            };
          });
          default = null;
          example = {domain = "ssh.example.com";};
          description = ''
            Where people reach the SSH server, as Forgejo shows it in its clone
            links. Takes precedence over the address an exposure provides.
            Without either, Forgejo shows the website's domain and `listenPort`.
          '';
        };

        alias = mkOption {
          type = types.nullOr (types.strMatching "[A-Za-z0-9._-]+");
          default = null;
          example = "forgejo";
          description = ''
            SSH alias for users including `security.ssh.with-peers`, so that
            `<alias>:<owner>/<repo>.git` works. Null creates none.
          '';
        };
      };

    # A record only makes an alias, so without `alias` there is nothing to
    # publish; SSH works either way. Without `endpoint`, the exposure publishes
    # the alias instead, with its own address.
    sshPeers = {host, ...}: let
      inherit (host.settings.sys.forgejo) user;
      ssh = host.settings.sys.forgejo.with-ssh;
    in
      lib.optional (ssh.alias != null && ssh.endpoint != null) {
        inherit (ssh) alias;
        address = ssh.endpoint.domain;
        inherit (ssh.endpoint) port;
        inherit user;
      };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.forgejo.with-ssh;
        owner = "sys.forgejo.with-ssh";
        name = "Forgejo's SSH server";
      })
    ];

    nixos = {
      host,
      config,
      ...
    }: let
      cfg = host.settings.sys.forgejo.with-ssh;
      listener = amanako.lib.listenerOf cfg;
    in {
      assertions = [
        {
          # An exposure sets SSH_DOMAIN too.
          assertion = cfg.alias == null || config.services.forgejo.settings.server ? SSH_DOMAIN;
          message = ''
            sys.forgejo.with-ssh: the alias `${toString cfg.alias}` has no address to point to.
            Include an exposure such as `den.aspects.sys.tailscale-exposure.forgejo-ssh`, or set
            `settings.sys.forgejo.with-ssh.endpoint.domain` on ${host.name}.
          '';
        }
      ];

      services.forgejo.settings.server =
        {
          DISABLE_SSH = false;
          START_SSH_SERVER = true;
          SSH_LISTEN_HOST = listener.address;
          SSH_LISTEN_PORT = listener.port;
          SSH_PORT =
            if cfg.endpoint != null
            then cfg.endpoint.port
            else lib.mkDefault listener.port;
        }
        // lib.optionalAttrs (cfg.endpoint != null) {
          SSH_DOMAIN = cfg.endpoint.domain;
        };

      networking.firewall = amanako.lib.listenFirewall listener;

      # Ports below 1024 (such as 22) take a capability, which Forgejo's
      # sandbox drops. It has no effect inside a user namespace.
      systemd.services.forgejo.serviceConfig = lib.mkIf (listener.port < 1024) {
        AmbientCapabilities = ["CAP_NET_BIND_SERVICE"];
        CapabilityBoundingSet = lib.mkForce ["CAP_NET_BIND_SERVICE"];
        PrivateUsers = lib.mkForce false;
      };
    };
  };
}
