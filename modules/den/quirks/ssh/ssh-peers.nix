{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  # Hosts contribute, while users read the records of every host.
  amanako.quirkKinds.sshPeers = ["host"];

  den.quirks.sshPeers = {
    description = ''
      Addresses at which a host's SSH servers are reachable. Aspects that know
      an address (a static LAN address, a tether link) contribute one record
      each; `security.ssh.with-peers` collects them from every host and turns them
      into client-side `Host` entries. They log in as the source host's
      `security.ssh.loginUser`, unless the record names a user, as services
      with an SSH server of their own do (`sys.forgejo.with-ssh`).
    '';

    type = types.submodule {
      options = {
        alias = mkOption {
          type = types.strMatching "[A-Za-z0-9._-]+";
          example = "host-usb";
          description = "SSH `Host` alias for this address.";
        };

        address = mkOption {
          type = types.str;
          example = "10.0.0.2";
          description = "Hostname or IP address the alias connects to.";
        };

        port = mkOption {
          type = types.nullOr types.port;
          default = null;
          example = 2222;
          description = "Port the alias connects to. Null leaves the client's default, 22.";
        };

        user = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "git";
          description = "User the alias logs in as. Null means the source host's `security.ssh.loginUser`.";
        };
      };
    };
  };
}
