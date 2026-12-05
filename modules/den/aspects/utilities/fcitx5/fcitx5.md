# Fcitx5 configuration specifics

`den.aspects.utilities.fcitx5` enables fcitx5 through Home Manager and starts
it if on Niri. Configure it for a user by contributing to the `fcitx5Settings`
quirk from a user aspect that includes it.
For example, create a dedicated subaspect which den.aspects.<user> includes:

```nix
{den, ...}: {
  den.aspects.<user>.fcitx5 = {
    includes = [den.aspects.utilities.fcitx5];

    fcitx5Settings = {pkgs, ...}: {
      addons = with pkgs; [
        # GTK frontend for initial manual configuration / GUI overview
        fcitx5-gtk
      ];

      groups = [
        # English (US)
        "us"
        # English (UK, Colemak)
        "gb-colemak"
      ];

      settings.globalOptions = {
        Behavior.ActiveByDefault = true;
      };
    };
  };
}
```

## Groups

A group slug is an XKB layout code (`us`, `de`, `rs`) or a layout and variant
joined with a dash (`rs-alternatequotes`, `us-intl`). The
`utilities.fcitx5.settings-collector` aspect reads
`xkeyboard-config`'s layout registry via IFD and derives:

- the engine: `keyboard-<slug>` (the one exception being `mozc` which is handled manually);
- the fcitx group name: the registry's human-readable description, e.g.
  `Serbian (Cyrillic, with guillemets)` for `rs-alternatequotes`.

The first selected group becomes fcitx's default group.
Groups from several contributors are concatenated and deduplicated.

To find layouts and variants:

- [`xkeyboard-config(7) § LAYOUTS`](https://man.archlinux.org/man/xkeyboard-config.7#LAYOUTS)
  lists layouts and variants with descriptions.
- [`localectl list-x11-keymap-layouts` and
  `localectl list-x11-keymap-variants <layout>`](https://wiki.archlinux.org/title/Xorg/Keyboard_configuration)
  print the codes on a running system.
- [Upstream `rules/base.xml`](https://gitlab.freedesktop.org/xkeyboard-config/xkeyboard-config/-/blob/master/rules/base.xml)
  is the registry the collector reads.

## `defaultLayout`

`settings.utilities.fcitx5.settings-collector.defaultLayout` is a typed
user setting (default `"us"`). It is used as the group's `"Default Layout"`
and as the fallback group when no `groups` are contributed.

On Niri this must match the compositor's XKB layout: fcitx5's keyboard engine
only does its own keycode→keysym translation when the current input method's
layout differs from the group's `"Default Layout"`, otherwise it uses the
system layout and passes Niri's `us` keysyms through. It is validated against
the layouts in `xkeyboard-config` during evaluation.
