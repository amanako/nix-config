{amanako, ...}: {
  niri.niriSettingsCollector = {
    description = ''
      Aspect assembling all of settings emitted by niriSettings quirk.
      Contributions are merged with `amanako.lib.strictMerge`: attribute sets deep-merged,
      lists concatenated, and anything else (scalars, and a keybind's whole
      `action`) must agree across contributors. Disagreements are reported as
      Home Manager assertions.
    '';

    hm = {
      niriSettings,
      lib,
      config,
      inputs',
      ...
    }: let
      # A keybind declares exactly one action, and its arguments (e.g.
      # `spawn`'s command) must not be concatenated with another
      # contributor's, so the whole `action` is one leaf.
      isAction = path: _: lib.length path == 3 && lib.head path == "binds" && lib.last path == "action";

      # The four coordinates of a cubic Bézier curve, meaningful only together.
      isCurve = path: _: lib.last path == "curve-args";

      merged =
        niriSettings
        |> amanako.lib.strictMerge {
          name = "niriSettings";
          isLeaf = path: value: path != [] && (isAction path value || isCurve path value);
        };
    in {
      # Reference: https://github.com/sodiboo/niri-flake/blob/main/docs.md#programsnirisettings
      programs.niri.settings =
        merged.value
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
        };

      inherit (merged) assertions;
    };
  };
}
