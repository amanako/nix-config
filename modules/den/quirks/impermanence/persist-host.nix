{amanako, ...}: {
  den.quirks.persistHost = {
    description = "Host files and directories to persist across reboots.";

    type = amanako.lib.persistenceType {
      where = "absolute or relative to root";
      directory = "/var/lib/nixos";
      file = "/etc/machine-id";
      owner = "root";
    };
  };
}
