# Niri

[Niri] is a scrollable-tiling Wayland compositor. The repository configures it
through a set of aspects in the `ui/niri` namespace, backed by
[niri-flake](https://github.com/sodiboo/niri-flake) and enabled on both the
NixOS and Home Manager side.

Because niri is a per-user desktop, include it from a **user** aspect.

<!-- toc -->

- [Namespace and aggregators](#namespace-and-aggregators)
- [How settings are collected](#how-settings-are-collected)
- [Binds](#binds)
  * [Keyboard backlight](#keyboard-backlight)
- [Mirror](#mirror)
- [Cursor](#cursor)
- [Caveats](#caveats)

<!-- tocstop -->

## Namespace and aggregators

The namespace is declared with `inputs.den.namespace "niri" false`, which
exposes:

| Attribute | Contents |
|---|---|
| `niri.full` | Everything: `niri._` plus `niri.animations._`. |
| `niri._` | Every direct aspect (`entry`, `binds`, `input`, `layout`, ...). |
| `niri.animations._` | Animation subaspects (`window`, `other`, `smoothened`). |

Individual aspects can be mixed and matched if you do not want all of it, for
example `niri.entry` only, or `niri.entry` + `niri.binds`.

`niri.entry` also enables niri on the user's host, so that display managers offer it.

## How settings are collected

Every niri aspect contributes to the `niriSettings` quirk, and so can yours. To
change a value an aspect already sets, use `lib.mkForce`; see
[using-aspects.md](../../../../../docs/using-aspects.md#changing-what-has-no-setting).
The collector itself provides the focus ring, `animations.slowdown` and the
`xwayland-satellite` path. A contribution replaces those without `lib.mkForce`.

## Binds

`Mod` is **Super** (Alt in a nested niri). `Mod+Shift+Slash` shows all
binds on screen.

The spawn binds read `user.preferences.effective`, so they follow the user's
`preferences.term`, `browser`, `editor`, and `fileManager` rather than hardcoded
program names.

Extra binds are another contribution:

```nix
niriSettings.binds = {
  "Mod+Shift+W".action.spawn = "firefox";
};
```

The volume, brightness, hibernate and poweroff binds are left out while a desktop shell
is active, since shells claim those keys themselves.

### Keyboard backlight

```nix
settings.niri.binds.keyboard-backlight = {
  device = "asus::kbd_backlight";
  step = 10; # default, in percent
};
```

List candidate device names with:

```bash
nix run nixpkgs#brightnessctl -- -l
```

When `device` is `null` (default), no binds are generated. Otherwise `Alt+Up`
and `Alt+Down` run a small nu script that raises/lowers backlight brightness by
`step` percent of the maximum (at least one hardware level). The script uses `brightnessctl`
and nushell, both referenced through their derivations.

## Mirror

```nix
settings.niri.mirror = {
  sourceOutput = "eDP-1";   # default
  targetOutput = "HDMI-A-1"; # default null, which disables mirroring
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
niri keeps its default cursor and no package is added. Setting only one of them
fails the build.

## Caveats

- **System binds are skipped when a shell is active.** That is intentional; if
  you want both, add the keys yourself under a different bind name.
- **`niri.full` is broad.** It pulls in every subaspect, including animations
  with custom shaders. Include individual aspects if you want a minimal setup.
- **Cursor package names must exist in nixpkgs.** A typo fails with the `throw`
  message from the cursor lookup.

[Niri]: https://github.com/YaLTeR/niri
