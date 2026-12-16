{
  niri.niriSettingsCollector = {
    description = ''
      Aspect assembling all of settings emitted by niriSettings quirk.
      Contributions are merged per top-level key: lists are concatenated,
      attribute sets deep-merged, and anything else (scalars) must agree across
      contributors. Disagreements and keybinds claimed with different actions
      are reported as Home Manager assertions.
    '';

    hm = {
      niriSettings,
      lib,
      config,
      inputs',
      ...
    }: let
      isMergeable = values:
        builtins.all builtins.isList values || builtins.all builtins.isAttrs values;

      # Merge one top-level key. Scalars (or mixed kinds) can't be merged; the
      # first value is kept only so evaluation can reach the assertion below.
      mergeKey = values:
        if builtins.all builtins.isList values
        then values |> builtins.concatLists |> lib.unique
        else if builtins.all builtins.isAttrs values
        then values |> lib.foldl' lib.recursiveUpdate {}
        else builtins.head values;

      merged = niriSettings |> lib.zipAttrsWith (_: mergeKey);

      scalarConflicts =
        niriSettings
        |> lib.zipAttrs
        |> lib.filterAttrs (_: values: !(isMergeable values) && lib.length (lib.unique values) > 1);

      # A keybind may declare exactly one action. When several contributors
      # bind the same key, recursiveUpdate merges their `action`s into one
      # attrset with several keys.
      hasSeveralActions = keybind:
        keybind ? action && lib.length (lib.attrNames keybind.action) > 1;

      bindConflicts = (merged.binds or {}) |> lib.filterAttrs (_: hasSeveralActions);

      # Keep a single action on conflicting keybinds, so niri's `kdl leaf` type
      # doesn't fail before the assertion below can report the conflict.
      coalesceAction = keybind:
        if hasSeveralActions keybind
        then let
          actionName = lib.head (lib.attrNames keybind.action);
        in
          keybind // {action.${actionName} = keybind.action.${actionName};}
        else keybind;

      normalizeBinds = settings:
        settings
        // lib.optionalAttrs (settings ? binds) {
          binds = settings.binds |> lib.mapAttrs (_: coalesceAction);
        };
    in {
      # Reference: https://github.com/sodiboo/niri-flake/blob/main/docs.md#programsnirisettings
      programs.niri.settings =
        merged
        |> lib.recursiveUpdate {
          xwayland-satellite.path =
            inputs'.niri.packages.xwayland-satellite-unstable
            |> lib.getExe;

          animations.slowdown = 1.5;
          layout.focus-ring = {
            width = 4;
            # Get config from hm since there is stylix, needs attention
            active.color =
              config
              |> lib.attrByPath ["lib" "stylix" "colors" "withHashtag" "base0D"] "#7fc8ff";
          };
        }
        |> normalizeBinds;

      assertions =
        (scalarConflicts
          |> lib.mapAttrsToList (name: values: {
            assertion = false;
            message = ''
              niriSettings: contributions disagree on `${name}`: ${lib.generators.toPretty {multiline = false;} values}.
              Set it in a single aspect.
            '';
          }))
        ++ (bindConflicts
          |> lib.mapAttrsToList (key: keybind: {
            assertion = false;
            message = ''
              niriSettings: keybind `${key}` is bound to several actions (${lib.attrNames keybind.action |> lib.concatStringsSep ", "}).
              Bind it in a single aspect.
            '';
          }));
    };
  };
}
