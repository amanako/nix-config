{lib, ...}: {
  den.aspects.ui.launchers.conflict-manager = {
    description = ''
      Collector asserting that at most one launcher is active. Included by
      every launcher-providing aspect, each of which names itself through the
      `launcherProvider` quirk. Only included aspects contribute, so the count
      is exact.
    '';

    hm = {launcherProvider, ...}: let
      active = lib.unique launcherProvider;
    in {
      assertions = [
        {
          assertion = lib.length active <= 1;
          message = ''
            ui.launchers.conflict-manager: Multiple aspects providing launchers are active: (${lib.concatStringsSep ", " active}).
            They would all claim the same keybinding and the compositor would silently grant it to an unspecified winner; keep exactly one launcher.
          '';
        }
      ];
    };
  };
}
