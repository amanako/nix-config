{
  den.quirks.fcitx5Settings = {
    description = ''
      Contributions to `homeManager.programs.i18n.inputMethod.fcitx5`.

      A contribution may set `groups` to a list of group slugs from the
      `utilities.fcitx5.settings-collector` catalog, which is read from
      `xkeyboard-config`'s layout registry via IFD; the first group is the
      default and each group's input method engine is inferred. `addons` and
      `settings` (e.g. `globalOptions`) are forwarded as-is and folded with
      `lib.recursiveUpdate`.
    '';
  };
}
