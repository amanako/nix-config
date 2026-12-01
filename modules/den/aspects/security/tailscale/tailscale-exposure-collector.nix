{lib, ...}: {
  den.aspects.security.tailscale._exposure-collector = {
    description = "Validate that Tailscale outward ports are unique per host.";

    nixos = {tailscaleExposure, ...}: let
      entries =
        tailscaleExposure
        |> lib.concatMap (
          entry:
            if builtins.isList entry
            then entry
            else [entry]
        );

      grouped = entries |> builtins.groupBy (entry: toString entry.port);

      duplicates =
        grouped
        |> lib.filterAttrs (_: group: builtins.length group > 1)
        |> lib.attrValues;

      formatGroup = group: let
        port = toString (lib.head group).port;
        owners =
          group
          |> map (entry: "${entry.service} (${lib.concatStringsSep "." entry.aspectPath}, ${entry.mode or "serve"}, ${entry.proto})")
          |> lib.concatStringsSep ", ";
      in "Tailscale port ${port} is claimed by multiple services: ${owners}";
    in {
      assertions =
        duplicates
        |> map (group: {
          assertion = false;
          message = formatGroup group;
        });
    };
  };
}
