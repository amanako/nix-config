{lib, ...}: {
  den.aspects.ui.bars.conflict-manager = {
    description = ''
      Collector warning when more than one top-layer bar is active. Included by
      every bar aspect, each of which names itself through the `barProvider`
      quirk. Only included aspects contribute, so the count is exact.
    '';

    hm = {barProvider, ...}: let
      active = lib.unique barProvider;
    in {
      warnings = lib.optional (lib.length active > 1) ''
        ui.bars.conflict-manager: Multiple aspects providing bars are included: (${lib.concatStringsSep ", " active}).
        Running multiple top-layer bars is likely unintended; remove all but one choice if you did not intend to stack them.
      '';
    };
  };
}
