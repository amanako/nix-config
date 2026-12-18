{
  lib,
  inputs,
  ...
}: let
  # Every nixpkgs flake input, keyed by its input name (e.g. "nixpkgs",
  # "nixpkgs-stable"). Input names double as channel names everywhere:
  # settings, quirks and the resulting pkgs namespaces.
  channelInputs =
    inputs
    |> lib.filterAttrs (name: _: lib.hasPrefix "nixpkgs" name);

  channels = lib.attrNames channelInputs;

  secondaryChannelsFor = entity: lib.filter (channel: channel != entity.defaultChannel) channels;

  mkChannelSet = entity: channel: rawConfig: prev:
    if channel == entity.defaultChannel
    then prev
    else
      import channelInputs.${channel} {
        inherit (prev.stdenv.hostPlatform) system;
        config = rawConfig;
      };

  # Fold per-aspect quirk contributions into one attrset. Conflicting pins
  # are rejected by `conflictAssertions`, so the merge order never matters.
  collect = packageChannels: packageChannels |> lib.mergeAttrsList;

  conflictAssertions = quirk: packageChannels:
    packageChannels
    |> lib.zipAttrs
    |> lib.mapAttrs (_: lib.unique)
    |> lib.filterAttrs (_: chans: lib.length chans > 1)
    |> lib.mapAttrsToList (pkg: chans: {
      assertion = false;
      message = "${quirk}: '${pkg}' is pinned to several channels (${lib.concatStringsSep ", " chans}); pin it in one place.";
    });

  overlay = entity: packageChannels: rawConfig: _final: prev: let
    declared = packageChannels |> collect;

    # Each secondary channel as a namespace: pkgs.<channel>.<pkg>.
    namespaces =
      lib.genAttrs (secondaryChannelsFor entity) (channel: mkChannelSet entity channel rawConfig prev);

    # Packages explicitly pinned via the quirk, resolved from their channel.
    swaps =
      declared
      |> lib.filterAttrs (_pkg: channel: channel != entity.defaultChannel)
      |> lib.mapAttrs (pkg: channel: (mkChannelSet entity channel rawConfig prev).${pkg});
  in
    namespaces // swaps;
in {
  den.aspects.basic.channel-collector = {
    description = ''
      Collector which assembles package channels: exposes every non-default
      channel as `pkgs.<channel>.<pkg>` (e.g. `pkgs.nixpkgs-stable.<pkg>`, where
      the channel name is the flake input name) and resolves packages pinned via
      the `packageChannels` quirk from their chosen channel.
    '';

    # Channel names are validated by the quirk's type.
    nixos = {
      host,
      packageChannels,
      config,
      ...
    }: {
      nixpkgs.overlays = [
        (overlay host packageChannels config.nixpkgs.config)
      ];

      assertions = conflictAssertions "packageChannels" packageChannels;
    };
  };

  den.aspects.basic.channel-user-collector = {
    description = ''
      Home Manager collector which applies userPackageChannels to the user's
      private package set, using the host's defaultChannel as its base and
      resolving explicitly pinned packages from their selected input.
    '';

    hm = {
      host,
      userPackageChannels,
      config,
      ...
    }: {
      # The host supplies the base package set for each user's Home Manager config.
      nixpkgs.overlays = let
        # Null, unlike in NixOS, until something sets it (e.g. an unfree package).
        rawConfig =
          if config.nixpkgs.config == null
          then {}
          else config.nixpkgs.config;
      in [
        (overlay host userPackageChannels rawConfig)
      ];

      assertions = conflictAssertions "userPackageChannels" userPackageChannels;
    };
  };
}
