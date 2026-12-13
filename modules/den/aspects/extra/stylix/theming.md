# Theming (Stylix)

Theming is handled by [Stylix], which generates colour schemes for supported
programs from a base16 scheme. The repository wraps it in two aspects so the
system and each user can pick a theme independently:

| Aspect | Scope | Purpose |
|---|---|---|
| `den.aspects.extra.stylix-host` | host | Imports Stylix into NixOS with the host's base scheme. |
| `den.aspects.extra.stylix-host.base-settings` | host | `theme` and icon settings, plus opacity and font defaults. |
| `den.aspects.extra.stylix-user` | user | Imports Stylix into Home Manager for each user. |
| `den.aspects.extra.stylix-user.base-settings` | user | Optional per-user theme override and monospace font. |

`stylix-host` provides `stylix-user` to every user of the host, so including the
host aspect is enough to theme graphical users. There are no `enable` toggles:
inclusion is the opt-in.

<!-- toc -->

- [Enabling](#enabling)
- [Host settings](#host-settings)
- [User theme override](#user-theme-override)
- [Fonts and opacity](#fonts-and-opacity)
- [Opting out per user](#opting-out-per-user)
- [Customising through the quirks](#customising-through-the-quirks)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.extra.stylix-host
];
```

This imports the Stylix NixOS module, applies `stylixNixOSSettings` with
`enable = true` and `autoEnable = true`, and delivers `stylix-user` to the host's
users. Users with a graphical session (Niri, a bar, an editor) get the matching
Home Manager targets enabled automatically.

## Host settings

All settings are under `host.settings.extra.stylix-host.base-settings`:

| Setting | Default | Purpose |
|---|---|---|
| `theme` | `"gruvbox-material-dark-soft"` | Base16 scheme slug from `pkgs.base16-schemes`. |
| `icons.package` | `pkgs: pkgs.papirus-icon-theme` | Function taking `pkgs` and returning the icon package. |
| `icons.dark` | `"Papirus-Dark"` | Dark icon theme name. |
| `icons.light` | `"Papirus-Light"` | Light icon theme name. |

```nix
settings.extra.stylix-host.base-settings = {
  theme = "catppuccin-mocha";

  icons = {
    package = pkgs: pkgs.numix-icon-theme;
    dark = "Numix";
    light = "Numix";
  };
};
```

`theme` is resolved to `<pkgs.base16-schemes>/share/themes/<theme>.yaml`. The
scheme file's `variant` field (`light` or `dark`) is read at evaluation time and
used as Stylix's `polarity`, so light schemes get light polarity without a
separate setting.

The host aspect also fixes the serif font to the sans-serif font and hardcodes
`Inter` for sans-serif, `Twemoji` for emoji, and a set of window opacities
(applications `0.87`, desktop `0.85`, popups `0.86`, terminal `0.85`). Override
those through `stylixNixOSSettings` if needed (see below).

## User theme override

Each user's scheme defaults to the host theme. Set a per-user scheme under
`user.settings.extra.stylix-user.base-settings`:

```nix
den.hosts.x86_64-linux.<host>.users.<user> = {
  settings.extra.stylix-user.base-settings.theme = "catppuccin-latte";
};
```

`null` (the default) means "follow the host". A non-null value overrides
`base16Scheme` and `polarity` in that user's Home Manager Stylix configuration
only; the system theme stays as the host configured it.

## Fonts and opacity

The monospace font comes from `user.preferences.monofont`:

```nix
preferences.monofont = {
  package = "nerd-fonts.victor-mono"; # nixpkgs attribute path
  name = "VictorMono Nerd Font";     # family name reported by fontconfig
};
```

`stylix-user.base-settings` resolves the package with
`lib.attrByPath (lib.splitString "." monofont.package) null pkgs` and sets
`stylix.fonts.monospace`. There is no separate font option on the Stylix aspects;
change the preference instead so every consumer (terminal, editor, bar) stays
consistent.

Sans-serif and emoji fonts, icon themes, and opacities are host-wide. To change
them, contribute to the `stylixNixOSSettings` quirk from an aspect:

```nix
den.aspects.<host>.style-opacity = {
  stylixNixOSSettings = {
    opacity.terminal = 0.95;
    fonts.sansSerif.name = "Atkinson Hyperlegible Next";
  };
};
```

For user-scoped targets use `stylixHMSettings` the same way.

## Opting out per user

`stylix-user` merges `enable = lib.mkDefault true` into the user's
`stylixHMSettings`, so any aspect for that user can turn it off:

```nix
den.aspects.<user>.no-stylix = {
  stylixHMSettings.enable = false;
};
```

The `hm` lambda only imports the Stylix Home Manager module when the host did
**not** include `stylix-host`; otherwise it relies on the module that Stylix's
NixOS module already pulls in. This avoids defining the module twice.

## Customising through the quirks

`stylixNixOSSettings` and `stylixHMSettings` are quirks: each aspect contributes
a fragment and the Stylix aspects merge the result. They are also how individual
targets are disabled, usually with a comment explaining why:

| Target | Disabled by | Reason |
|---|---|---|
| `kde` (HM) | `stylix-user.base-settings` | Spams `E79` in nixvim on startup. |
| `rofi` (HM) | `stylix-user` | Upstream still uses the renamed `programs.rofi.font`. |
| `waybar` (HM) | `waybar` aspect | Waybar is themed by its own settings. |
| `limine` / `plymouth` (NixOS) | boot aspects | Boot visuals are configured directly. |
| `gtksourceview` (both) | `niri.other` | Stylix overrides it locally, breaking binary-cache hits for dependents (e.g. `inkscape`). |

See `docs/design.md` for the quirk model.

## Caveats

- **One host theme, several user themes.** The NixOS module themes system
  services and greeters with the host scheme; a per-user override only affects
  that user's Home Manager targets. Mixing a light user theme with a dark system
  theme can look inconsistent in applications that read system colours (GTK
  portals, some login screens).
- **Scheme slugs must exist in `pkgs.base16-schemes`.** Evaluation fails when the
  file is missing, which is usually a typo.
- **`theme` is evaluated, not built.** `polarity` is derived by reading the
  scheme file during evaluation, so changing the theme always changes the
  derivation hash.
- **Users get Stylix through the host.** Including `stylix-user` manually is only
  needed for a user on a host that does not include `stylix-host`.

[Stylix]: https://github.com/nix-community/stylix
