{
  lib,
  inputs,
  ...
}: let
  channels =
    inputs
    |> lib.attrNames
    |> lib.filter (lib.hasPrefix "nixpkgs")
    |> lib.types.enum;
in {
  amanako.quirkKinds.packageChannels = "host";

  den.quirks.packageChannels = {
    description = ''
      Set the channel from which a package should be resolved in the host's
      Nixpkgs package set. Format is
      `packageChannels.$PACKAGE_NAME = $CHANNEL`, where PACKAGE_NAME is the attribute
      name in nixpkgs and CHANNEL is a channel name (full nixpkgs flake input
      name, e.g. `nixpkgs-stable`), matching the values of `host.defaultChannel`.
    '';

    type = lib.types.attrsOf channels;
  };

  amanako.quirkKinds.userPackageChannels = "user";

  den.quirks.userPackageChannels = {
    description = ''
      Set the channel from which a package should be resolved in a user's
      Home Manager package set. Format is
      `userPackageChannels.$PACKAGE_NAME = $CHANNEL`, where PACKAGE_NAME is
      the attribute name in nixpkgs and CHANNEL is a channel name (full
      nixpkgs flake input name, e.g. `nixpkgs-stable`).
    '';

    type = lib.types.attrsOf channels;
  };
}
