# `amanako.lib.strictMerge`: deep merge of quirk contributions with explicit duplicate semantics.
#
# Collectors use it instead of `lib.foldl lib.recursiveUpdate {}`, which keeps
# the last contribution's value without notice. The rules:
#
# - Missing: a key no contribution sets is absent from the result, so the
#   consumer's own default applies.
# - Priorities: a value may be wrapped in `lib.mkOverride` (`lib.mkDefault`,
#   `lib.mkForce`); unwrapped values have the default priority, 100. Only the
#   values with the winning (lowest) priority are merged, the rest are
#   dropped. As in the module system, a priority on an attribute set applies
#   to each of its keys, so `cursor = lib.mkDefault {...}` yields per key.
# - Attribute sets are merged key by key, recursively. Derivations and other
#   module system values (`_type`, e.g. `lib.mkIf`) are not recursed into;
#   they are leaves.
# - Lists are concatenated in contribution order, leaving out elements an earlier
#   contribution already has. Repeats within one contribution are kept, since
#   they can be meaningful (`curve-args = [0.22 1.0 0.36 1.0]`).
# - Leaves (anything else, and any value `isLeaf` selects) must be equal
#   across the contributions that set them at the winning priority. Unequal
#   values are a conflict: the first value is kept, so evaluation can reach
#   the assertion that reports it.
#
# `isLeaf path value` lets a collector keep a list or attribute set whole,
# e.g. a niri keybind's `action`, whose arguments must not be concatenated. Use
# it for every list whose positions matter.
{lib, ...}: {
  amanako.lib.strictMerge = {
    name,
    isLeaf ? _path: _value: false,
  }: contributions: let
    isMergeableAttrs = value:
      builtins.isAttrs value && !lib.isDerivation value && !(value ? _type);

    isOverride = value: builtins.isAttrs value && value._type or null == "override";

    priorityOf = value:
      if isOverride value
      then value.priority
      else lib.modules.defaultOverridePriority;

    unwrap = value:
      if isOverride value
      then value.content
      else value;

    # Push a priority on an attribute set down to its keys.
    pushDown = value:
      if isOverride value && isMergeableAttrs value.content
      then value.content |> lib.mapAttrs (_: lib.mkOverride value.priority)
      else value;

    # Keep the values with the winning priority, unwrapped.
    byPriority = values: let
      winning = values |> map priorityOf |> lib.foldl' lib.min (priorityOf (builtins.head values));
    in
      values |> lib.filter (value: priorityOf value == winning) |> map unwrap;

    mergeAt = path: rawValues: let
      asLeaf = builtins.any (isLeaf path) rawValues;
      values =
        (
          if asLeaf
          then rawValues
          else rawValues |> map pushDown
        )
        |> byPriority;
    in
      if !asLeaf && builtins.all isMergeableAttrs values
      then let
        merged = values |> lib.zipAttrsWith (key: mergeAt (path ++ [key]));
      in {
        value = merged |> lib.mapAttrs (_: result: result.value);
        conflicts = merged |> lib.attrValues |> lib.concatMap (result: result.conflicts);
      }
      else if !asLeaf && builtins.all builtins.isList values
      then {
        value = values |> lib.foldl' (acc: list: acc ++ (list |> lib.filter (item: !lib.elem item acc))) [];
        conflicts = [];
      }
      else let
        distinct = lib.unique values;
      in {
        value = builtins.head values;
        conflicts = lib.optional (lib.length distinct > 1) {
          inherit path;
          values = distinct;
        };
      };

    result =
      if contributions == []
      then {
        value = {};
        conflicts = [];
      }
      else mergeAt [] contributions;
  in
    result
    // {
      # Home Manager / NixOS assertions, one per conflicting path.
      assertions =
        result.conflicts
        |> map (conflict: {
          assertion = false;
          message = ''
            ${name}: contributions disagree on `${lib.showAttrPath conflict.path}`: ${lib.generators.toPretty {multiline = false;} conflict.values}.
            Set it in a single aspect.
          '';
        });
    };
}
