{
  den,
  inputs,
  noctalia,
  ...
}: {
  imports = [(inputs.den.namespace "noctalia" false)];

  flake-file = {
    # Pinned to a revision of the cachix branch (the latest *cached* build at
    # the time); unmaintained here, probes (modules/checks/probes.nix)
    # validate this revision.
    inputs.noctalia.url = "github:noctalia-dev/noctalia/3de8094d7c4f661f37e621e64280766887f91d39";

    nixConfig = {
      extra-substituters = ["https://noctalia.cachix.org"];
      extra-trusted-public-keys = [
        "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
      ];
    };
  };

  noctalia.full = {
    description = "Full aggregator for the noctalia desktop shell (v5) aspects, including all sub-aspects.";

    includes = [
      noctalia._
      noctalia.niri
      noctalia.settings._
    ];
  };

  noctalia.entry = {
    description = ''
      A sleek and minimal desktop shell thoughtfully crafted for Wayland.

      This is the new v5 version which is currently in beta phase.
      It is recommended to use this version.
    '';

    # Don't enable bar for users who don't include corresponding aspect
    includes = [
      (
        den.lib.policy.when ({user, ...}: !user.hasAspect noctalia.bar) {
          hm.programs.noctalia.settings.bar.default.enabled = false;
        }
      )
    ];

    persistUser = {
      directories = [
        ".local/state/noctalia/clipboard"
      ];

      files = [
        ".local/state/noctalia/.setup-complete"
        ".local/state/noctalia/screen_time.json"

        ".cache/noctalia/location.json"
        ".cache/noctalia/shell-state.json"
        ".cache/noctalia/weather.json"
      ];
    };

    hm = {
      imports = [
        inputs.noctalia.homeModules.default
      ];

      programs.noctalia.enable = true;
    };
  };
}
