{den, ...}: {
  flake-file.nixConfig = {
    abort-on-warn = false;
    auto-optimise-store = true;
    accept-flake-config = true;

    extra-experimental-features = [
      "pipe-operators" # For nix
      "pipe-operator" # For lix
    ];
  };

  den.aspects.core.nix.common = {
    description = ''
      Highly recommended general-purpose nix settings.
    '';

    includes = [
      den.aspects.core.nix.fleet-caches
    ];

    # Reduce build time by preserving git caches
    provides.to-users.persistUser.directories = [
      ".cache/nix"
    ];

    nixos.nix.settings = {
      # Number of logical cores to use in parallel
      # "auto" will use all available
      max-jobs = "auto";
      # Based on quide from https://bmcgee.ie/posts/2023/12/til-how-to-optimise-substitutions-in-nix/
      max-substitution-jobs = 128;
      http-connections = 128;
      # Use all available cores
      cores = 0;

      trusted-users = [
        # All users present in "wheel" group
        "@wheel"
      ];
    };
  };
}
