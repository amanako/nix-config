{
  den,
  lib,
  ...
}: {
  den.aspects.security.pi-hole.with-password = {
    description = ''
      Pi-hole with a password on its web interface, which has none otherwise.
    '';

    includes = [den.aspects.security.pi-hole];

    hostSecrets.password = {
      name = "pi-hole-password";
      file = "pi-hole.yaml";
      key = "password";
      restartUnits = ["pihole-ftl.service"];
      description = "Password of the Pi-hole web interface.";
      # FTL can't store a password itself, as NixOS makes `pihole.toml`
      # read-only, and it only reads one from the environment.
      nixos = {path, ...}: {
        config,
        pkgs,
        ...
      }: {
        systemd.services.pihole-ftl.serviceConfig = {
          LoadCredential = ["web-password:${path}"];
          ExecStart = lib.mkForce (pkgs.writeShellScript "pihole-ftl-with-password" ''
            set -e
            FTLCONF_webserver_api_password=$(< "$CREDENTIALS_DIRECTORY/web-password")
            export FTLCONF_webserver_api_password
            exec ${lib.getExe config.services.pihole-ftl.package} no-daemon
          '');
        };
      };
    };
  };
}
