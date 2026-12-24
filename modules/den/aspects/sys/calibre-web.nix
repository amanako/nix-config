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
  den.aspects.sys.calibre-web = {
    description = ''
      Calibre-Web book server. Its Calibre database lives in the `calibre`
      subdirectory of the shared library, leaving the library root free for
      loose documents that are synced but not indexed by Calibre.
    '';

    includes = [
      den.aspects.sys.book-library
    ];

    persistHost.directories = ["/var/lib/calibre-web"];

    hostSettings =
      amanako.lib.listenOptions {
        name = "Calibre-Web";
        port = 8083;
      }
      // {
        enableUploads = mkOption {
          type = types.bool;
          default = true;
          example = false;
          description = "Whether books can be added to the library through the Calibre-Web interface.";
        };
      };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.calibre-web;
        owner = "sys.calibre-web";
        name = "Calibre-Web";
      })
    ];

    nixos = {
      host,
      config,
      ...
    }: let
      cfg = host.settings.sys.calibre-web;
      library = host.settings.sys.book-library;
      calibreLibrary = "${library.path}/calibre";
      listener = amanako.lib.listenerOf cfg;
    in {
      networking.firewall = amanako.lib.listenFirewall listener;

      services.calibre-web = {
        enable = true;

        listen = {
          ip = listener.address;
          inherit (listener) port;
        };

        options = {
          inherit calibreLibrary;
          enableBookUploading = cfg.enableUploads;
          enableBookConversion = true;
        };
      };

      users.users.calibre-web.extraGroups = ["books"];

      # Calibre-Web refuses to start without an existing metadata.db, so create
      # an empty Calibre library on first boot before the web app is started.
      systemd.services.calibre-library-init = {
        description = "Initialize the Calibre library database";
        wantedBy = ["multi-user.target"];
        before = ["calibre-web.service"];
        serviceConfig = {
          Type = "oneshot";
          User = "calibre-web";
          Group = "books";
          UMask = "0007";
        };
        script = ''
          if [ ! -f ${lib.escapeShellArg "${calibreLibrary}/metadata.db"} ]; then
            ${lib.getExe' config.services.calibre-web.calibrePackage "calibredb"} \
              --with-library ${lib.escapeShellArg calibreLibrary} \
              add --empty --title "Welcome — safe to delete"
          fi
        '';
      };
    };
  };
}
