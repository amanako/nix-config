# Fails when an aspect spread over several files sets the same reserved key
# (`hostSettings`, `partOf`, ...) in more than one of them. Den merges what it
# knows, such as `includes` and classes, but keeps only the last definition of a
# reserved key, so the settings in the others would vanish without a message.
{
  config,
  inputs,
  lib,
  options,
  ...
}: let
  inherit (config.den.lib.aspects.fx.keyClassification) isStructuralKey;
  inherit (config.den) reservedKeys;

  contentKeys = config.den.classes // config.den.quirks;

  # The attribute sets in `value`, looking through `mkIf`, `mkMerge` and
  # priorities. A definition under `mkIf` counts whatever its condition.
  valuesOf = value:
    if !(builtins.isAttrs value)
    then []
    else if value._type or null == "merge"
    then value.contents |> lib.concatMap valuesOf
    else if lib.elem (value._type or null) ["if" "override" "order"]
    then valuesOf value.content
    else lib.optional (!(value ? _type)) value;

  # `{key; file;}` for each reserved key set in `node`, where `key` is its path
  # (`den.aspects.security.sops.hostSettings`).
  reservedIn = {
    file,
    path,
    # At the root of the tree and of a namespace every name is an aspect's, and
    # further down that of a class or quirk holds content.
    isRoot ? false,
  }: node:
    valuesOf node
    |> lib.concatMap (lib.mapAttrsToList (name: value: let
      path' = path ++ [name];
    in
      if !isRoot && lib.elem name reservedKeys
      then [
        {
          inherit file;
          key = lib.concatStringsSep "." path';
        }
      ]
      # What the aspect sends to others, by receiver.
      else if name == "provides" || name == "_"
      then
        reservedIn {
          inherit file;
          path = path ++ ["provides"];
          isRoot = true;
        }
        value
      else if isStructuralKey name || (!isRoot && contentKeys ? ${name})
      then []
      else
        reservedIn {
          inherit file;
          path = path';
        }
        value))
    |> lib.concatLists;

  # Every definition of `den`. What aspects define as `niri.<aspect>` reaches
  # `den.ful.niri` under the file declaring the namespace, so take it from the
  # option `niri`, which knows the real files. Aspects written as
  # `den.ful.<namespace>.<aspect>` aren't seen.
  definitions =
    (options.den.definitionsWithLocations
      |> lib.concatMap ({
        file,
        value,
      }:
        valuesOf value
        |> map (den: {
          inherit file;
          value = removeAttrs den ["ful"];
        })))
    ++ (lib.attrNames config.den.ful
      |> lib.concatMap (namespace:
        options.${namespace}.definitionsWithLocations
        |> map ({
          file,
          value,
        }: {
          inherit file;
          value.ful.${namespace} = value;
        })));

  # Definitions of `den`, as `{file; value;}`, to one line for each key set more
  # than once.
  repeatedKeys = definitions:
    definitions
    |> lib.concatMap ({
      file,
      value,
    }:
      valuesOf value
      |> lib.concatMap (den:
        reservedIn {
          inherit file;
          path = ["den" "aspects"];
          isRoot = true;
        } (den.aspects or {})
        ++ (valuesOf (den.ful or {})
          |> lib.concatMap (lib.mapAttrsToList (namespace:
            reservedIn {
              inherit file;
              path = [namespace];
              isRoot = true;
            }))
          |> lib.concatLists)))
    |> lib.groupBy (found: found.key)
    |> lib.filterAttrs (_: found: lib.length found > 1)
    |> lib.mapAttrsToList (key: found: "${key}: ${found |> map (each: lib.removePrefix "${inputs.self}/" (toString each.file)) |> lib.concatStringsSep ", "}");
in {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    define = file: value: {inherit file value;};
    settings.hostSettings.example = {};
  in {
    checks.reserved-keys = mkEvalTests "reserved-keys" {
      # Keep the key in one of the files. Settings can be split with `imports`.
      testSetInOneFileOnly = {
        expr = repeatedKeys definitions;
        expected = [];
      };

      # Or the test above would pass by finding nothing at all.
      testFindsRealOnes = {
        expr = let
          twice = definitions ++ definitions |> repeatedKeys;
          has = key: twice |> lib.any (lib.hasPrefix "${key}: ");
        in
          map has ["den.aspects.security.sops.hostSettings" "niri.cursor.userSettings" "den.aspects.core.disks.disko-collector.partOf"];
        expected = [true true true];
      };

      testReportsTwoFiles = {
        expr = repeatedKeys [
          (define "a.nix" {aspects.x.y = settings;})
          (define "b.nix" {aspects = lib.mkMerge [{x.y = settings;} {x.z = settings;}];})
        ];
        expected = ["den.aspects.x.y.hostSettings: a.nix, b.nix"];
      };

      testReportsNamespacesAndDeliveries = {
        expr = repeatedKeys [
          (define "a.nix" {
            ful.ns.x = settings;
            aspects.x.provides.to-hosts = settings;
          })
          (define "b.nix" {
            ful.ns.x = settings;
            aspects.x.provides.to-hosts = settings;
          })
        ];
        expected = ["den.aspects.x.provides.to-hosts.hostSettings: a.nix, b.nix" "ns.x.hostSettings: a.nix, b.nix"];
      };

      # As in `security.sops`: the second file adds a class only. Different keys
      # don't clash either.
      testSplitWithoutClashIsFine = {
        expr = repeatedKeys [
          (define "a.nix" {aspects.x = settings // {nixos = {};};})
          (define "b.nix" {aspects.x.nixos = {};})
          (define "c.nix" {aspects.x.userSettings = {};})
        ];
        expected = [];
      };
    };
  };
}
