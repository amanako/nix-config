{
  amanako,
  den,
  niri,
  ...
}: {
  niri.niriSettingsCollector = {
    partOf = niri.entry;

    description = ''
      Merges all settings contributed through the `niriSettings` quirk.
      Contributions are merged with `amanako.lib.strictMerge`: attribute sets deep-merged,
      lists concatenated, and anything else (scalars, and a keybind's whole
      `action`) must agree across contributors. Disagreements are reported as
      Home Manager assertions.
    '';

    hm = {
      niriSettings,
      lib,
      config,
      host,
      user,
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
          xwayland-satellite.path = lib.getExe inputs'.niri.packages.xwayland-satellite-unstable;

          animations.slowdown = 1.5;
          layout.focus-ring = {
            width = 4;
            active.color =
              if
                amanako.lib.includesAspect {
                  inherit host;
                  entity = user;
                }
                den.aspects.extra.stylix
              then config.lib.stylix.colors.withHashtag.base0D
              else "#7fc8ff";
          };
        };

      inherit (merged) assertions;
    };
  };
}
