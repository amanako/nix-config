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
  den.aspects.security.ssh = {
    description = ''
      OpenSSH: the server for hosts, and the client with its agent for users.
      Neither half needs the other: a user including it doesn't turn on the
      host's server.
    '';

    entityKinds = ["host" "user"];

    hostSettings = {host, ...}: {
      addresses = mkOption {
        type = types.attrsOf types.str;
        default = {};
        example = {
          lan = "192.168.1.10";
        };
        description = ''
          Addresses this host's SSH server is reachable at, keyed by a suffix.
          Each becomes the client alias `<host>-<suffix>` for users including
          `security.ssh.with-peers`. Aspects that derive an address themselves
          (e.g. `core.hardware.raspberry-pi.usb-gadget-ether-device`) add theirs without it.
        '';
      };

      loginUser = let
        primaryUsers =
          host.users
          |> lib.filterAttrs (_: user: user.isPrimaryUser)
          |> lib.attrNames;
      in
        mkOption {
          type = types.nullOr types.str;
          default = lib.findFirst (_: true) null primaryUsers;
          defaultText = "the host's primary user, if any";
          description = ''
            User that peers log in as through the aliases of `addresses`.
            `null` leaves the user to the client's SSH configuration.
          '';
        };

      permitRootLogin = mkOption {
        type = types.enum [
          "yes"
          "without-password"
          "prohibit-password"
          "forced-commands-only"
          "no"
        ];
        default = "no";
        description = "Value for sshd PermitRootLogin.";
      };

      rootAuthorizedKeys = mkOption {
        type = types.listOf types.str;
        default = [];
        description = "Public keys allowed to log in as root.";
      };
    };

    # Also called when only a user includes the aspect: no server to publish then.
    sshPeers = {host, ...}:
      lib.optionals (amanako.lib.includesAspect {inherit host;} den.aspects.security.ssh) (
        host.settings.security.ssh.addresses
        |> lib.mapAttrsToList (suffix: address: {
          alias = "${host.name}-${suffix}";
          inherit address;
        })
      );

    # Claimed although its module opens the port, so that another service on
    # every address clashes with it instead of passing for the opened one.
    ports = [
      {
        port = 22;
        scope = "any";
        owner = "security.ssh";
        description = "OpenSSH server";
      }
    ];

    persistHost = {config, ...}: {
      files =
        config.services.openssh.hostKeys
        |> map (key: key.path);
    };

    nixos = {host, ...}: let
      cfg = host.settings.security.ssh;
    in {
      services.openssh = {
        enable = true;
        settings = {
          # Security hardening
          PasswordAuthentication = false;
          KbdInteractiveAuthentication = false;
          PermitRootLogin = cfg.permitRootLogin;
        };
      };

      users.users.root.openssh.authorizedKeys.keys = cfg.rootAuthorizedKeys;
    };

    hm = {
      programs.ssh = {
        enable = true;
        enableDefaultConfig = false;
      };

      services.ssh-agent.enable = true;
    };
  };
}
