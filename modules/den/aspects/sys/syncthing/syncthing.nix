{
  amanako,
  den,
  ...
}: {
  den.aspects.sys.syncthing.book-serve = {
    description = "Always-on Syncthing hub for syncing the shared book library to other devices.";

    includes = [
      den.aspects.sys.book-library
    ];

    persistHost.directories = ["/var/lib/syncthing"];

    # The web GUI. The sync ports, opened by `openDefaultPorts`, are claimed
    # from the firewall.
    hostSettings = amanako.lib.listenOptions {
      name = "the Syncthing web GUI";
      port = 8384;
    };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.syncthing.book-serve;
        owner = "sys.syncthing.book-serve";
        name = "the Syncthing web GUI";
      })
    ];

    nixos = {host, ...}: let
      listener = amanako.lib.listenerOf host.settings.sys.syncthing.book-serve;
    in {
      networking.firewall = amanako.lib.listenFirewall listener;

      services.syncthing = {
        enable = true;
        openDefaultPorts = true;
        guiAddress = amanako.lib.listenHostPort listener;

        # Keep pairing and folder sharing done through the web UI instead of
        # declaring device IDs here: a declarative folder would reset manually
        # shared devices on every restart.
        overrideDevices = false;
        overrideFolders = false;
      };

      users.users.syncthing.extraGroups = ["books"];
    };
  };
}
