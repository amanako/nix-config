{
  amanako,
  den,
  ...
}: {
  den.aspects.security.tailscale.authkey-sops = {
    description = ''
      Authenticate Tailscale with this host's sops-encrypted auth key.
      Every host needs its own encrypted copy of the key, by default in
      `tailscale-authkey.yaml` of its `security.sops-host.secretsDir`.
    '';

    includes = [
      den.aspects.security.tailscale
      den.aspects.security.sops-host
    ];

    hostSettings = {host, ...}: {
      authKey = amanako.lib.mkSecretOption {
        sops = host.settings.security.sops-host;
        file = "tailscale-authkey.yaml";
        key = "key";
        description = "Tailscale auth key the host logs in with.";
      };
    };

    nixos = {
      host,
      config,
      ...
    }: {
      sops.secrets.tailscaleKey = amanako.lib.toSopsSecret host.settings.security.tailscale.authkey-sops.authKey;

      services.tailscale.authKeyFile = config.sops.secrets.tailscaleKey.path;
    };
  };
}
