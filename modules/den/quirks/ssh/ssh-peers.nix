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
      Addresses at which a host's SSH server is reachable. Aspects that know an
      address (a static LAN address, a tether link) contribute one record
      each; `security.ssh.peers` collects them from every host and turns them
      into client-side `Host` entries, logging in as the source host's
      `security.ssh.loginUser`.
    '';

    type = types.submodule {
      options = {
        alias = mkOption {
          type = types.strMatching "[A-Za-z0-9._-]+";
          example = "kintoru-usb";
          description = "SSH `Host` alias for this address.";
        };

        address = mkOption {
          type = types.str;
          example = "10.0.0.2";
          description = "Hostname or IP address the alias connects to.";
        };
      };
    };
  };
}
