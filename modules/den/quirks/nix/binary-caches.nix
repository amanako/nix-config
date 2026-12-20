{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.binaryCaches = "host";

  den.quirks.binaryCaches = {
    description = ''
      Binary caches a host serves. Published by cache servers such as
      `sys.harmonia` and collected from the whole fleet by
      `core.nix.fleet-caches`, which makes every other host substitute from
      them.
    '';

    type = types.submodule {
      options = {
        url = mkOption {
          type = types.strMatching "https?://.+";
          example = "http://host:8080";
          description = "Base URL of the cache, as a substituter.";
        };

        publicKey = mkOption {
          type = types.strMatching "[^:]+:.+";
          example = "host-1:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=";
          description = "Public key, as `name:base64`, the cache's narinfo signatures are checked against.";
        };

        priority = mkOption {
          type = types.int;
          example = 5;
          description = "Substituter priority. Lower wins.";
        };
      };
    };
  };
}
