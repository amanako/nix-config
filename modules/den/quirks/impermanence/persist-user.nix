{amanako, ...}: {
  den.quirks.persistUser = {
    description = "User files and directories to persist across reboots.";

    type = amanako.lib.persistenceType {
      where = "relative to the home directory";
      directory = "Documents";
      file = "Documents/myfile.txt";
      owner = "user";
    };
  };
}
