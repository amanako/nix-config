# Tests for `basic.channel-collector` and `basic.channel-user-collector`: how
# packageChannels contributions are merged and when they conflict.
{
  lib,
  inputs,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    aspects = (import ../den/aspects/basic/channel-collector.nix {inherit lib inputs;}).den.aspects.basic;

    host.defaultChannel = "nixpkgs";

    hostCollector = packageChannels:
      aspects.channel-collector.nixos {
        inherit host packageChannels;
        config.nixpkgs.config = {};
      };

    userCollector = userPackageChannels:
      aspects.channel-user-collector.hm {
        inherit host userPackageChannels;
        config.nixpkgs.config = {};
      };

    messagesOf = result: result.assertions |> map (assertion: assertion.message);

    # Attribute names the overlay adds. Names are known without importing any
    # channel, so this stays cheap.
    overlayNamesOf = result: (lib.head result.nixpkgs.overlays) {} {} |> lib.attrNames;
  in {
    checks.channel-collector = mkEvalTests "channel-collector" {
      testAgreeingPinsPass = {
        expr = hostCollector [{hello = "nixpkgs-stable";} {hello = "nixpkgs-stable";}] |> messagesOf;
        expected = [];
      };

      testDistinctPackagesPass = {
        expr = hostCollector [{hello = "nixpkgs-stable";} {cowsay = "nixpkgs";}] |> messagesOf;
        expected = [];
      };

      testConflictingPinsAssert = {
        expr = hostCollector [{hello = "nixpkgs";} {hello = "nixpkgs-stable";}] |> messagesOf;
        expected = [
          "packageChannels: 'hello' is pinned to several channels (nixpkgs, nixpkgs-stable); pin it in one place."
        ];
      };

      testUserConflictsAssert = {
        expr = userCollector [{hello = "nixpkgs";} {hello = "nixpkgs-stable";}] |> messagesOf;
        expected = [
          "userPackageChannels: 'hello' is pinned to several channels (nixpkgs, nixpkgs-stable); pin it in one place."
        ];
      };

      # Secondary channels become namespaces; only packages pinned away from
      # the default channel are swapped in.
      testOverlayExposesChannelsAndSwaps = {
        expr = hostCollector [{hello = "nixpkgs-stable";} {cowsay = "nixpkgs";}] |> overlayNamesOf;
        expected = ["hello" "nixpkgs-stable"];
      };
    };
  };
}
