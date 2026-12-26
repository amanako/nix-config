{
  amanako,
  lib,
  ...
}: {
  den.aspects.sys.forgejo = {
    description = ''
      Forgejo is a cross-platform, open-source web server for hosting a software development forge.
      For usage with hosts acting as servers
    '';

    hostConflicts.assertions = [
      (
        {
          host,
          config,
          ...
        }: let
          isNormal = user: config.users.users.${user}.isNormalUser;
          users =
            host.users
            |> builtins.attrNames
            |> lib.filter isNormal;
          forgejoUser = host.settings.sys.forgejo.user;
        in [
          {
            target = ["sys.forgejo"];
            subject = ["multiple users"];
            assertion = !(users |> lib.elem forgejoUser);
            message = {
              target,
              subject,
            }: ''
              ${lib.concatStringsSep ", " target}: ${lib.concatStringsSep ", " subject}: Login user under the name "${forgejoUser}" found!
              Please pick a dedicated system user for `${host.name}.settings.sys.forgejo.user` or rename/remove normal user "${forgejoUser}".
            '';
          }
        ]
      )
    ];

    hostSettings = {host, ...}: let
      cfg = host.settings.sys.forgejo;
    in
      amanako.lib.listenOptions {
        name = "Forgejo's web server";
        port = 8003;
      }
      // {
        user = lib.mkOption {
          type = lib.types.str;
          example = "git";
          description = "User account under which forgejo instance runs.";
        };

        group = lib.mkOption {
          type = lib.types.str;
          default = cfg.user;
          description = "Group of user \"${cfg.user}\". Read-only following the same user name.";
          readOnly = true;
        };

        persistDir = lib.mkOption {
          type = lib.types.path;
          default = "/var/lib/forgejo";
          example = "/var/forgejo";
          description = "Directory for keeping all persistent forgejo data.";
        };

        useLtsPackage = lib.mkOption {
          type = lib.types.bool;
          default = true;
          example = false;
          description = "Whether to use the default pkgs.forgejo-lts for the service. If false, uses pkgs.forgejo instead.";
        };

        disableRegistration = lib.mkOption {
          type = lib.types.bool;
          default = true;
          example = false;
          description = ''
            It isn’t the server or the admin CLI
            Whether to disallow registration of new users.
            When set to default of true, admin has to be created via the CLI, and users can be created from the web UI by admin, but can't register themselves.
            With this option set to false, anyone who has access to the instance can create account effortlessly, via the web UI,
            admin or not (first created user on web UI becomes admin).
          '';
        };
      };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.forgejo;
        owner = "sys.forgejo";
        name = "Forgejo's web server";
      })
    ];

    persistHost = {host, ...}: let
      cfg = host.settings.sys.forgejo;
    in {
      directories = [
        cfg.persistDir
      ];
    };

    nixos = {
      host,
      pkgs,
      ...
    }: let
      cfg = host.settings.sys.forgejo;
      listener = amanako.lib.listenerOf cfg;
      forgejoPackage =
        if cfg.useLtsPackage
        then pkgs.forgejo-lts
        else pkgs.forgejo;
    in {
      # Interacting with instance via CLI.
      environment.systemPackages = [forgejoPackage];

      # Module system assertion fires if two users with the same name have different homes.
      # Temporary satisfy module system condition so the custom descriptive host assertion above fires instead.
      users = lib.optionalAttrs (!(host.users ? ${cfg.user})) {
        users.${cfg.user} = {
          home = cfg.persistDir;
          useDefaultShell = true;
          inherit (cfg) group;
          isSystemUser = true;
        };

        groups.${cfg.user} = {};
      };

      services.forgejo = {
        enable = true;
        package = forgejoPackage;
        inherit (cfg) user group;
        stateDir = cfg.persistDir;

        settings = {
          service.DISABLE_REGISTRATION = cfg.disableRegistration;
          server = {
            HTTP_ADDR = listener.address;
            HTTP_PORT = listener.port;
            DISABLE_SSH = lib.mkDefault true;
          };
        };
      };

      networking.firewall = amanako.lib.listenFirewall listener;
    };
  };
}
