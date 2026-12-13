# Gaming stack (`extra.gaming`)

| Aspect | Scope | Purpose |
|---|---|---|
| `den.aspects.extra.gaming.steam` | user | Steam, GameMode (`enableRenice`), Gamescope, Protontricks, font closure, Proton-GE (or `proton-cachyos-bin_edge` with `chaotic`), and `.local/share/Steam` persistence. |
| `den.aspects.extra.gaming.lutris` | user | Lutris (with `steamSupport = false`), GameMode + sandbox injection via `lutrisSandbox` quirk, and `.config/lutris` + `.local/share/lutris` persistence. |
| `den.aspects.extra.gaming.lutris.gamescope` | user | Injects a FSR-configured `gamescope` wrapper into Lutris's FHS sandbox (includes `lutris`). |
| `den.aspects.extra.gaming.optimizations` | user or host | Imports `nix-gaming` `platformOptimizations` + `pipewireLowLatency` and enables `rtkit`. |
| `den.aspects.extra.gaming.unstable-packages` | user or host | Switches `gamescope` / `steam` to `gamescope_git` / `jovian-chaotic.steam` + `luxtorpeda-bin_edge` (includes `chaotic`). |

<!-- toc -->

- [Enabling](#enabling)
- [Unfree packages and Chaotic-Nyx interactions](#unfree-packages-and-chaotic-nyx-interactions)
- [Lutris & Gamescope upscaling](#lutris--gamescope-upscaling)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.extra.gaming.steam
  den.aspects.extra.gaming.lutris.gamescope
  den.aspects.extra.gaming.optimizations
];
```

Include them on the user: what the host needs (`programs.steam`, GameMode,
PipeWire settings) reaches it through `provides.to-hosts`, while persistence and
the Lutris package are per user and wouldn't reach users from a host.

## Unfree packages and Chaotic-Nyx interactions

- `extra.gaming.steam` includes `den.batteries.unfree` for `"steam"`,
  `"steam-unwrapped"`, and `"steam-jupiter-unwrapped"`, so no global
  `allowUnfree` is needed.
- `extra.gaming.lutris` overrides `pkgs.lutris` with `steamSupport = false` so
  users who only want Lutris do not trigger unfree failures when Steam is not
  allowed.
- Including `den.aspects.extra.bleeding-edge.chaotic` automatically switches
  Steam's `extraCompatPackages` from `proton-ge-bin` to
  `proton-cachyos-bin_edge` (and Lutris's gamescope wrapper uses
  `gamescope_git` when present).

## Lutris & Gamescope upscaling

`extra.gaming.lutris.gamescope` exposes `user.settings.extra.gaming.lutris.gamescope.upscale`:

| Setting | Default | Purpose |
|---|---|---|
| `fsrSharpness` | `2` | FSR sharpness (`0` sharpest to `20` softest). |
| `extraFlags` | `[]` | Extra flags prepended before the game command (e.g. `["--x11"]`). |

For per-game Lutris UI configuration, `CAP_SYS_NICE` behavior in bubblewrap
sandboxes, and GameMode verification, see
[lutris/gamescope-upscaling.md](lutris/gamescope-upscaling.md).

## Caveats

- **`capSysNice` is disabled when using `lutris.gamescope`.** Bubblewrap strips
  `CAP_SYS_NICE`, causing nested gamescope to abort if enabled, so
  `lutris.gamescope` forces `programs.gamescope.capSysNice = false` over
  `steam`'s `true`.
- **Binary cache:** `extra.gaming.optimizations` adds `nix-gaming.cachix.org`
  and `extra.gaming.unstable-packages` pulls `chaotic` (`nyx-cache.chaotic.cx`).
