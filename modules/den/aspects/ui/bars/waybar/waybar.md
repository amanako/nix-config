# Waybar (`ui.bars.waybar`)

`den.aspects.ui.bars.waybar` configures Waybar as a Home Manager systemd user
service (`graphical-session.target`) paired with `ui.bars.waybar.style` and
`ui.bars.conflict-manager`.

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Conditional modules and click actions](#conditional-modules-and-click-actions)
- [Theming and conflicts](#theming-and-conflicts)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.ui.bars.waybar
];

# modules/users/<user>/entry/<user>.nix
settings.ui.bars.waybar.location = "London, UK"; # required, no default
```

| Setting | Default | Purpose |
|---|---|---|
| `location` | *(required)* | Location string passed to `wttrbar --location` for the `custom/weather` module. |

## Conditional modules and click actions

- **Click actions** open TUIs in `user.preferences.effective.term` depending on
  which utility aspects the user includes:
  - `cpu` / `memory` → `btop` when `utilities.btop` is included.
  - `bluetooth` → `bluetui` when `utilities.bluetui` is included.
  - `network` → `wifitui` when `utilities.wifitui` is included.
  - `pulseaudio` → `ncpamixer` (left click) and `wpctl` mute toggle (right click).
- **MPRIS & `playerctld`:** omitted when `noctalia.entry` is included, because
  Noctalia registers its own non-standard `dev.noctalia.Mpris` bus service and
  handles media controls itself.

## Theming and conflicts

- `waybar` disables Stylix's `waybar` Home Manager target (`stylixHMSettings`)
  and styles itself in `ui.bars.waybar.style` using Stylix's
  `lib.stylix.colors.withHashtag` palette (falling back to its built-in Gruvbox
  `fallbackPalette` when Stylix is absent) and `user.preferences.monofont.name`.
- `ui.bars.conflict-manager` emits an evaluation **warning** if more than one
  bar aspect (`waybar`, `noctalia.bar`, `noctalia-shell.bar`, `dms.bar`) is
  included simultaneously.

## Caveats

- **`location` has no default.** Forgetting `settings.ui.bars.waybar.location`
  when `waybar` is included fails evaluation.
