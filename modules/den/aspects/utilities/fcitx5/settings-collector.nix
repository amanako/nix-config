{lib, ...}: let
  # `name` is the user-visible group name. `layout` defaults to "us" because
  # Niri does not let fcitx5 change the compositor XKB layout (only GNOME/KDE
  # can): fcitx5's keyboard engine only does its own keycode→keysym translation
  # when the current IM's layout differs from the group's Default Layout,
  # otherwise it "uses system one" and passes Niri's us keysyms through.
  # Providing an engine's package (e.g. fcitx5-mozc-ut) is the contributor's
  # job via `addons`.
  groupCatalog = {
    default = {
      name = "Default";
      engine = "keyboard-us";
    };
    jp = {
      name = "JP";
      engine = "mozc";
    };
    srCyrillic = {
      name = "SR - Cyrilic";
      engine = "keyboard-rs-alternatequotes";
    };
    srLatin = {
      name = "SR - Latin";
      engine = "keyboard-rs-latinalternatequotes";
    };
    ru = {
      name = "RU";
      engine = "keyboard-ru";
    };
    de = {
      name = "DE";
      engine = "keyboard-de";
    };
    fr = {
      name = "FR";
      engine = "keyboard-fr";
    };
  };

  validGroups = lib.attrNames groupCatalog;
  # `types.listOf.check` only checks "is a list" in current nixpkgs, so the
  # enum is applied to each element explicitly.
  groupType = lib.types.enum validGroups;

  validateGroups = groups: let
    invalid =
      if builtins.isList groups
      then lib.filter (group: !(groupType.check group)) groups
      else [];
  in
    if builtins.isList groups && invalid == []
    then groups
    else
      throw ''
        fcitx5Settings.groups must be a list of group names (${lib.concatStringsSep ", " validGroups}).
        Got: ${builtins.toJSON groups}
      '';

  # The first selected group becomes GroupOrder 0 (the default group). Each
  # group maps 1:1 to its catalog engine, which becomes both DefaultIM and the
  # group's only item.
  mkInputMethod = groups:
    groups
    |> lib.unique
    |> validateGroups
    |> lib.imap0 (index: slug: let
      key = toString index;
      spec = groupCatalog.${slug};
    in {
      GroupOrder.${key} = spec.name;
      "Groups/${key}" = {
        Name = spec.name;
        "Default Layout" = spec.layout or "us";
        DefaultIM = spec.engine;
      };
      "Groups/${key}/Items/0".Name = spec.engine;
    })
    |> lib.foldl' lib.recursiveUpdate {};
in {
  den.aspects.utilities.fcitx5.settings-collector = {
    description = ''
      Assembles the `fcitx5Settings` quirk into `i18n.inputMethod.fcitx5`.
      Contributors pick a list of groups from `groupCatalog`; the engine is
      inferred from the catalog, the first group is the default one, and groups
      from several contributors are concatenated. `addons` and `settings`
      (e.g. `globalOptions`) are forwarded as-is and folded with
      `lib.recursiveUpdate`.
    '';

    hm = {fcitx5Settings, ...}: let
      allGroups =
        fcitx5Settings
        |> lib.concatMap (entry:
          if entry ? groups
          then validateGroups entry.groups
          else [])
        |> lib.unique;

      allGroupsWithFallback =
        if builtins.length allGroups == 0
        then allGroups ++ ["default"]
        else allGroups;

      forwarded =
        fcitx5Settings
        |> map (entry: removeAttrs entry ["groups"])
        |> lib.foldl' lib.recursiveUpdate {};
    in {
      i18n.inputMethod.fcitx5 = lib.mkMerge [
        {waylandFrontend = lib.mkDefault true;}
        forwarded
        {
          settings.inputMethod = mkInputMethod allGroupsWithFallback;
        }
      ];
    };
  };
}
