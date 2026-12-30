{den, ...}: {
  den.aspects.security.tailscale.with-authkey = {
    description = ''
      Tailscale logging in by itself with an auth key, instead of by hand with
      `tailscale up`. Every host needs a key of its own.
    '';

    includes = [den.aspects.security.tailscale];

    hostSecrets.authKey = {
      name = "tailscaleKey";
      file = "tailscale-authkey.yaml";
      key = "key";
      description = "Tailscale auth key the host logs in with.";
      nixos = {path, ...}: {services.tailscale.authKeyFile = path;};
    };
  };
}
