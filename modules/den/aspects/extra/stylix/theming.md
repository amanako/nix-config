# Theming (Stylix)

Theming is handled by [Stylix], which generates colour schemes for supported
programs from a base16 scheme. One aspect, `den.aspects.extra.stylix`, serves both:

- A **host** including it themes itself and sends it to its Home Manager users.
- A **user** follows the host's theme or sets their own. A user can also include
  it on a host without it.

Its settings come from the `base-settings` subaspect, included automatically.

<!-- toc -->

- [Choosing a theme](#choosing-a-theme)
- [Fonts and opacity](#fonts-and-opacity)
- [Opting out per user](#opting-out-per-user)
- [Customising through the quirks](#customising-through-the-quirks)
- [Caveats](#caveats)

<!-- tocstop -->

## Choosing a theme

`settings.extra.stylix.base-settings.theme` is a scheme from
`pkgs.base16-schemes`. Set in the host's entry it themes the system and all users; set in
a user's entry it applies to that user only. List the names with:

```bash
ls $(nix build --no-link --print-out-paths nixpkgs#base16-schemes)/share/themes
```

The scheme file's `variant` field (`light` or `dark`) is read at evaluation time and
used as Stylix's `polarity`, so light schemes get light polarity without a
separate setting.

The host aspect also fixes the serif font to the sans-serif font and hardcodes
`Inter` for sans-serif, `Twemoji` for emoji, and a set of window opacities
(applications `0.87`, desktop `0.85`, popups `0.86`, terminal `0.85`). Change
those through `stylixNixOSSettings` if needed (see below).

## Fonts and opacity

The monospace font is `user.preferences.monofont` (see
[preferences.md](../../../../../docs/preferences.md)); change it there so that terminal,
editor and bar stay consistent.

Sans-serif and emoji fonts, icon themes, and opacities are host-wide. To change
them, contribute to the `stylixNixOSSettings` quirk from an aspect. `lib.mkForce` is needed to
replace the aspect's own values:

```nix
den.aspects.<host>.style-opacity = {
  stylixNixOSSettings = {pkgs, lib, ...}: {
    opacity.terminal = lib.mkForce 0.95;
    fonts.sansSerif = lib.mkForce {
      package = pkgs.atkinson-hyperlegible-next;
      name = "Atkinson Hyperlegible Next";
    };
  };
};
```

For user-scoped targets use `stylixHMSettings` the same way.

## Opting out per user

Exclude the aspect on the user:

```nix
den.aspects.<user>.excludes = [den.aspects.extra.stylix];
```

The host then also turns off Stylix's own Home Manager integration for that user,
which would otherwise theme them anyway.

## Customising through the quirks

`stylixNixOSSettings` and `stylixHMSettings` are quirks: each aspect contributes
a fragment and the Stylix aspects merge the result. They are also how individual
targets are disabled, usually with a comment explaining why:

| Target | Disabled by | Reason |
|---|---|---|
| `kde` (HM) | `stylix.base-settings` | Spams `E79` in nixvim on startup. |
| `river` (HM) | `stylix.base-settings` | Upstream still uses the renamed `wayland.windowManager.river`. |
| `waybar` (HM) | `waybar` aspect | Waybar is themed by its own settings. |
| `limine` / `plymouth` (NixOS) | boot aspects | Boot visuals are configured directly. |
| `gtksourceview` (both) | `stylix.base-settings` (NixOS), `niri.other` (HM) | Stylix overrides it locally, breaking binary-cache hits for dependents (e.g. `inkscape`). |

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

[Stylix]: https://github.com/nix-community/stylix
