# Display managers

Two TUI display manager aspects live under `modules/den/aspects/core/display-managers/`:

| Aspect | Purpose |
|---|---|
| `den.aspects.core.display-managers.ly` | Console TUI display manager (`ly`) with matrix animation, vi mode, and optional battery display. |
| `den.aspects.core.display-managers.lemurs` | Rust TUI display manager (`lemurs`) on TTY1; adds users to the `seat` group for Wayland. |

<!-- toc -->

- [`ly`](#ly)
  * [Finding `batteryID`](#finding-batteryid)
- [`lemurs`](#lemurs)

<!-- tocstop -->

## `ly`

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.core.display-managers.ly
];

# modules/hosts/<host>/entry/<host>.nix
settings.core.display-managers.ly.batteryID = "BAT0"; # optional, default null
```

### Finding `batteryID`

To display a laptop's battery percentage in `ly`, check its `native-path` with
`upower` (requires `core.hardware.battery` / `services.upower.enable`):

```bash
upower -b | grep -E 'vendor|model|native-path'
```

Set `settings.core.display-managers.ly.batteryID` to the reported `native-path`
(e.g. `"BAT0"` or `"BAT1"`). Leave it unset on machines without a battery;
a laptop without it gets an evaluation warning.

## `lemurs`

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.core.display-managers.lemurs
];
```

`lemurs` requires no settings. It runs on `tty = 1`, remembers the last
username, and automatically adds every host user to the `seat` group via
`provides.to-users.user.extraGroups = ["seat"]` so Wayland compositors can
claim seat access.
