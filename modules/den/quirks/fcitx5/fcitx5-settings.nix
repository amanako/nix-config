{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.quirks.fcitx5Settings = {
    description = ''
      Contributions to `homeManager.programs.i18n.inputMethod.fcitx5`.

      A contribution may set `groups` to a list of group slugs from the
      `utilities.fcitx5.settings-collector` catalog, which is read from
      `xkeyboard-config`'s layout registry via IFD; the first group is the
      default and each group's input method engine is inferred. `addons` are
      concatenated and `settings` (`globalOptions` and per-addon configs) are
      folded with `lib.recursiveUpdate`. `settings.inputMethod` is generated
      from `groups` by the collector and can't be contributed.
    '';

    type = types.submodule {
      options = {
        groups = mkOption {
          type = types.listOf types.str;
          default = [];
          example = ["us" "mozc"];
          description = ''
            Group slugs from the settings-collector catalog. They are validated
            by the collector, as the catalog needs `pkgs` to be read.
          '';
        };

        addons = mkOption {
          type = types.listOf types.package;
          default = [];
          description = "Fcitx5 addon packages.";
        };

        settings = mkOption {
          type = types.submodule {
            options = {
              globalOptions = mkOption {
                type = types.attrsOf types.attrs;
                default = {};
                example = {Behavior.ActiveByDefault = true;};
                description = "INI sections of fcitx5's global `config` file.";
              };

              addons = mkOption {
                type = types.attrsOf types.attrs;
                default = {};
                example = {classicui.globalSection.Theme = "example";};
                description = ''
                  Per-addon INI configs, keyed by addon name. Not to be confused
                  with the top-level `addons` packages.
                '';
              };
            };
          };
          default = {};
          description = "Settings forwarded to `i18n.inputMethod.fcitx5.settings`.";
        };
      };
    };
  };
}
