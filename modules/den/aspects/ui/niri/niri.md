# Niri

[Niri] is a scrollable-tiling Wayland compositor. The repository configures it
through a set of aspects in the `ui/niri` namespace, backed by
[niri-flake](https://github.com/sodiboo/niri-flake) and enabled on both the
NixOS and Home Manager side.

Because niri is a per-user desktop, include it from a **user** aspect.

<!-- toc -->

- [Namespace and aggregators](#namespace-and-aggregators)
- [Enabling](#enabling)
- [Settings collection](#settings-collection)
- [Binds](#binds)
  * [Workspace binds](#workspace-binds)
  * [System binds](#system-binds)
  * [Keyboard backlight](#keyboard-backlight)
- [Mirror](#mirror)
- [Layout, blur, rules, and animations](#layout-blur-rules-and-animations)
- [Input and environment](#input-and-environment)
- [Cursor](#cursor)
- [Example](#example)
- [Caveats](#caveats)

<!-- tocstop -->

## Namespace and aggregators

The namespace is declared with `inputs.den.namespace "niri" false`, which
exposes:

| Attribute | Contents |
|---|---|
| `niri.full` | Everything: `niri._` plus `niri.animations._`. |
| `niri._` | Every direct subaspect (`entry`, `binds`, `input`, `layout`, ...). |
| `niri.animations._` | Animation subaspects (`window`, `other`, `smoothened`). |

Individual aspects can be mixed and matched if you do not want all of it, for
example `niri.entry` only, or `niri.entry` + `niri.binds`.

## Enabling

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  niri.full
];
```

`niri.entry` does the enabling:

- NixOS: disables `niri-flake-polkit`, applies the niri overlay, and sets
  `programs.niri.enable = true` with `niri-unstable` so a display manager picks
  it up.
- Home Manager: imports the niri home module, applies the overlay, enables
  `programs.niri`, and installs `wl-clipboard`.

The same package (`inputs'.niri.packages.niri-unstable`) is used on both sides
so the NixOS session and Home Manager config agree.

## Settings collection

Every niri aspect contributes a fragment to the `niriSettings` quirk. The
`niri.niriSettingsCollector` aspect folds all fragments into
`programs.niri.settings`:

| Value kind | Merge rule |
|---|---|
| Lists | Concatenated, then de-duplicated (`lib.unique`). |
| Attribute sets | Deep-merged left to right (`lib.recursiveUpdate`). |
| Anything else | First contribution wins. |

This is why contributions are plain attrsets such as
`niriSettings.window-rules = [...]`; order matters for scalars and for list
uniqueness (first occurrence wins), but not for nested attrsets.

After folding, the collector injects a few fixed values:

- `xwayland-satellite.path` from the niri flake;
- `animations.slowdown = 1.5`;
- `layout.focus-ring` width `4` and `base0D` colour from Stylix.

Binds are then normalised: if a deep merge produced a keybind with more than one
action (two aspects claiming the same key), the collector keeps a single action
so niri's `kdl leaf` type stays valid instead of failing with an upstream type
error.

## Binds

`niri.binds` supplies the main keymap, with `Mod` bound to **Super** (from
`niri.input`; nested windows use Alt). Highlights:

| Bind | Action |
|---|---|
| `Mod+1..9` / `Mod+Ctrl+1..9` | Focus / move column to workspace. |
| `Mod+H/J/K/L` and arrows | Focus window/column/workspace. |
| `Mod+Shift+H/J/K/L` and arrows | Move column. |
| `Mod+C` / `Mod+F` | Center / maximize column. |
| `Mod+R` / `Mod+Shift+R` | Cycle / set preset column width. |
| `Mod+Tab` | Toggle overview. |
| `Mod+Q` / `Mod+Shift+E` | Close window / quit niri. |
| `Mod+V` / `Mod+Shift+V` | Toggle floating / switch focus to floating. |
| `Print`, `Ctrl+Print`, `Alt+Print` | Screenshot region / screen / window. |
| `Mod+T`, `Mod+B` | Spawn preferred terminal / browser. |
| `Mod+N`, `Mod+Y` | Terminal running preferred editor / file manager. |

The spawn binds read `user.preferences.effective`, so they follow the user's
`preferences.term`, `browser`, `editor`, and `fileManager` rather than hardcoded
program names.

Contributing extra binds is just another `niriSettings.binds` contribution:

```nix
niriSettings.binds = {
  "Mod+Shift+W".action.spawn = "firefox";
};
```

### Workspace binds

`niri.workspaces` declares two named workspaces, `dev` and `gaming`, in addition
to niri's dynamic ones. They are ordinary workspace names; bind them with
`focus-workspace = "dev"` (or move a column with
`move-column-to-workspace = "dev"`).

### System binds

`niri.binds.system` adds volume (`XF86Audio*` via `wpctl`), brightness
(`XF86MonBrightness*` via `brightnessctl`), hibernate (`Alt+Shift+H`) and
poweroff (`Mod+X`). It includes `ui.desktop-shells.metadata` and emits nothing
when a desktop shell is active, because shells like Noctalia or DMS claim those
keys themselves. Including both a shell and these binds would otherwise produce
duplicate (and possibly conflicting) bindings.

### Keyboard backlight

```nix
settings.niri.binds.keyboard-backlight = {
  device = "asus::kbd_backlight";
  step = 1; # default
};
```

List candidate device names with:

```bash
nix run nixpkgs#brightnessctl -- -l
```

When `device` is `null` (default), no binds are generated. Otherwise `Alt+Up`
and `Alt+Down` run a small nu script that raises/lowers backlight brightness by
`step` percent (default `10%`; minimum 1 unit). The script uses `brightnessctl`
and nushell, both referenced through their derivations.

## Mirror

```nix
settings.niri.mirror = {
  sourceOutput = "eDP-1";   # default
  targetOutput = "HDMI-A-1"; # no default; unset disables mirroring
};
```

`Mod+Shift+M` toggles mirroring: it kills an existing `wl-mirror`, checks that
`targetOutput` is present via `niri msg --json outputs`, and otherwise starts
`wl-mirror` from `sourceOutput`. A window rule opens the mirror window fullscreen,
unfocused, on `targetOutput`. If the output is not connected, a desktop
notification explains why nothing happened.

The aspect also sets `services.dunst.settings.global.monitor` to `sourceOutput`,
because notifications otherwise follow the mirrored output and can appear twice
or on the hidden display.

## Layout, blur, rules, and animations

| Aspect | What it sets |
|---|---|
| `niri.layout` | 6px gaps, transparent background, 50% default column width, preset widths (1/3, 1/2, 2/3), disabled border, soft shadow. |
| `niri.blur` | Enables blur (5 passes, offset 2, saturation 3) and layer/window rules with `0.87` opacity. The `main` layer namespace gets 12px rounded corners. |
| `niri.windowRules` | 12px rounded corners for tiled windows, floating PUP/QuickShell/Thunar/NVIDIA settings, full-width Zen and mpv. |
| `niri.animations.window` | Open/close easing plus custom shaders (slide + fade + slight scale). |
| `niri.animations.other` | Spring animations for workspace switch, movement, overview, screenshots, notifications. |
| `niri.animations.smoothened` | Custom resize shader that crossfades the old and reflowed content. |
| `niri.environment` | `XDG_*` and `QT_QPA_PLATFORM` for Wayland. |

These are ordinary `niriSettings` contributions, so they can be overridden or
extended the same way as binds. `niri.animations.smoothened` is optional and
demonstrates that animation shaders are just list/attrset contributions.

## Input and environment

`niri.input` sets `keyboard.track-layout = "window"`, Super/Alt as mod keys,
touchpad `dwt`, adaptive acceleration, two-finger scroll, mouse acceleration
`-0.5`, `warp-mouse-to-focus`, and workspace auto back-and-forth.

Override any of it through your own `niriSettings.input` contribution. Because
nested attrsets deep-merge, setting a single key does not drop the rest:

```nix
niriSettings.input.touchpad.natural-scroll = true;
```

## Cursor

```nix
settings.niri.other = {
  cursorName = "catppuccin-mocha-blue-cursors";
  cursorPackage = "catppuccin-cursors.mochaBlue";
};
```

`cursorPackage` is a nixpkgs attribute path (resolved with `attrByPath`), not a
derivation, because entries do not have `pkgs` in scope. When both are set, the
package is installed and `cursor.theme` is applied; when `cursorName` is `null`,
niri keeps its default cursor and no package is added. The type makes
`cursorName` required once `cursorPackage` is set.

The same aspect disables Stylix's `gtksourceview` target (both NixOS and HM),
because Stylix overrides the package locally and breaks binary-cache hits for
dependents such as Inkscape.

## Example

```nix
# modules/users/<user>/aspect/<user>.nix
den.aspects.<user>.desktop = {
  includes = [
    niri.full
  ];

  userSettings.niri = {
    binds.keyboard-backlight.device = "asus::kbd_backlight";
    mirror.targetOutput = "HDMI-A-1";
    other = {
      cursorName = "Capitaine Cursors (Gruvbox) - White";
      cursorPackage = "capitaine-cursors-themed";
    };
  };
};
```

## Caveats

- **Duplicate keybinds are not reported.** Two contributions claiming the same
  key are deep-merged and then reduced to a single action, so one of them wins
  silently. Name keys uniquely when adding binds.
- **System binds are skipped when a shell is active.** That is intentional; if
  you want both, add the keys yourself under a different bind name.
- **`niri.full` is broad.** It pulls in every subaspect, including animations
  with custom shaders. Include individual aspects if you want a minimal setup.
- **`targetOutput` has no default.** Mirroring stays off until you set it.
- **Cursor package names must exist in nixpkgs.** A typo fails with the `throw`
  message from the cursor lookup.

[Niri]: https://github.com/YaLTeR/niri
