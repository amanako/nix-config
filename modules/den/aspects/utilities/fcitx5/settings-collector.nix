{
  amanako,
  den,
  lib,
  ...
}: {
  den.aspects.utilities.fcitx5.settings-collector = {
    partOf = den.aspects.utilities.fcitx5;

    userSettings = {lib, ...}: {
      defaultLayout = lib.mkOption {
        type = lib.types.str;
        default = "us";
        example = "de";
        description = ''
          XKB layout used as a group's "Default Layout" when its catalog entry
          doesn't override it. On Niri this must match the compositor layout:
          fcitx5's keyboard engine only does its own keycode→keysym translation
          when the current IM's layout differs from the group's Default Layout,
          otherwise it "uses system one" and passes Niri's keysyms through.
          Validated against xkeyboard-config's layouts during evaluation, and
          used as the fallback group when no `groups` are contributed.
        '';
      };
    };

    description = ''
      Assembles the `fcitx5Settings` quirk into `i18n.inputMethod.fcitx5`.
      The group catalog - and therefore the enum - is read from
      `xkeyboard-config`'s layout registry via IFD. Contributors pick a list of
      group slugs; the engine is inferred and the group's fcitx name is the
      registry's human-readable description. The first group is the default
      one. Contributions are merged whole with `amanako.lib.strictMerge`:
      `groups` and `addons` are concatenated in contribution order, and
      contributions that set the same `settings` INI key must agree, or a
      Home Manager assertion fails. Groups are validated against the catalog
      once merged.
    '';

    hm = {
      fcitx5Settings,
      user,
      pkgs,
      ...
    }: let
      cfg = user.settings.utilities.fcitx5.settings-collector;

      # `builtins.split` has no capture groups here, so the separator slots are
      # empty lists and the content lives at even indices.
      xml = builtins.readFile "${pkgs.xkeyboard-config}/share/X11/xkb/rules/base.xml";

      firstTag = tag: chunk:
        builtins.head (
          builtins.split "</${tag}>" (
            builtins.elemAt (builtins.split "<${tag}>" chunk) 2
          )
        );

      descriptionOf = chunk: let
        parts = builtins.split "<description>" chunk;
      in
        if builtins.length parts > 2
        then builtins.head (builtins.split "</description>" (builtins.elemAt parts 2))
        else firstTag "name" chunk;

      layoutBlocks =
        xml
        |> builtins.split "<layout>"
        |> builtins.filter builtins.isString
        |> builtins.tail;

      validLayouts = layoutBlocks |> map (firstTag "name");
      layoutType = lib.types.enum validLayouts;

      # den builds settings options with only {user, host, lib} in scope, so a
      # `types.enum` over derived layouts can't live in the option declaration.
      # Validate the resolved value here, where pkgs and the layout set exist.
      validateDefaultLayout = layout:
        if layoutType.check layout
        then layout
        else
          throw ''
            settings.utilities.fcitx5.settings-collector.defaultLayout must be an
            XKB layout from xkeyboard-config (e.g. us, de, nz).
            Got: ${builtins.toJSON layout}
          '';

      defaultLayout = validateDefaultLayout cfg.defaultLayout;

      variantsOf = block:
        block
        |> builtins.split "<variant>"
        |> builtins.filter builtins.isString
        |> builtins.tail
        |> map (chunk: {
          slug = firstTag "name" chunk;
          name = descriptionOf chunk;
        });

      mkEntry = slug: name: engine: {
        name = slug;
        value = {
          inherit slug name engine;
        };
      };

      # Layouts and variants come from xkeyboard-config's registry, so group
      # slugs follow `<layout>` or `<layout>-<variant>` while `name` is the
      # human-readable description shown in fcitx. The only hand-written entry
      # is a non-XKB engine; its package is still supplied via `addons`.
      catalog =
        layoutBlocks
        |> lib.concatMap (block: let
          layout = firstTag "name" block;
          variantEntries = variantsOf block;
        in
          [(mkEntry layout (descriptionOf block) "keyboard-${layout}")]
          ++ (variantEntries |> map (variant: mkEntry "${layout}-${variant.slug}" variant.name "keyboard-${layout}-${variant.slug}")))
        |> builtins.listToAttrs
        |> lib.recursiveUpdate {
          mozc = {
            slug = "mozc";
            name = "Japanese (Mozc)";
            engine = "mozc";
          };
        };

      validGroups = lib.attrNames catalog;
      # `types.listOf.check` only checks "is a list" in current nixpkgs, so the
      # enum is applied to each element explicitly.
      groupType = lib.types.enum validGroups;

      validateGroups = groups: let
        invalid = groups |> lib.filter (group: !(groupType.check group));
      in
        if invalid == []
        then groups
        else let
          esc = builtins.fromJSON ''"\u001b"'';
          magenta = s: "${esc}[35m${s}${esc}[0m";
          predicate =
            if builtins.length invalid > 1
            then "are"
            else "is";
        in
          throw ''
            fcitx5Settings.groups must be a list of group slugs from
            xkeyboard-config corresponding to <layout>-<variant> from the rules file at ${xml}.
            Got: ${builtins.toJSON groups |> magenta} from which ${invalid |> map (el: magenta ''"${el}"'') |> lib.concatStringsSep ", "} ${predicate} not a valid slug.
            Please look at https://man.archlinux.org/man/xkeyboard-config.7#LAYOUTS or other users for reference.
          '';

      # The first selected group becomes GroupOrder 0 (the default group). Each
      # group maps 1:1 to its engine, which becomes both DefaultIM and the
      # group's only item.
      mkInputMethod = groups:
        groups
        |> lib.unique
        |> validateGroups
        |> lib.imap0 (index: slug: let
          key = toString index;
          spec = catalog.${slug};
        in {
          GroupOrder.${key} = spec.name;
          "Groups/${key}" = {
            Name = spec.name;
            "Default Layout" = spec.layout or defaultLayout;
            DefaultIM = spec.engine;
          };
          "Groups/${key}/Items/0".Name = spec.engine;
        })
        |> lib.foldl' lib.recursiveUpdate {};

      merged = fcitx5Settings |> amanako.lib.strictMerge {name = "fcitx5Settings";};

      # `mkInputMethod` validates the merged groups against the catalog.
      groups = merged.value.groups or [];
      groupsWithFallback =
        if groups == []
        then [defaultLayout]
        else groups;
    in {
      inherit (merged) assertions;

      i18n.inputMethod.fcitx5 = lib.mkMerge [
        {
          waylandFrontend = lib.mkDefault true;
          addons = merged.value.addons or [];
          settings = merged.value.settings or {};
        }
        {
          settings.inputMethod = mkInputMethod groupsWithFallback;
        }
      ];
    };
  };
}
