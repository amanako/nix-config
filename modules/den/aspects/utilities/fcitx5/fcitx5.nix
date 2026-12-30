{den, ...}: {
  den.aspects.utilities.fcitx5 = {
    description = "Input method framework with Wayland support.";

    includes = [
      den.aspects.utilities.fcitx5.settings-collector
    ];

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

    niriSettings = {
      spawn-at-startup = [
        {
          command = ["fcitx5"];
        }
      ];
    };

    hm = {
      home.sessionVariables = {
        GTK_IM_MODULE = "fcitx5";
        QT_IM_MODULE = "fcitx5";
      };

      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";
      };
    };
  };
}
