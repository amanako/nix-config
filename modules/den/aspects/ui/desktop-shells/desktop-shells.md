# Desktop shells (`noctalia`, `noctalia-shell`, `dms`)

Three Wayland desktop shells are provided as den namespaces under
`modules/den/aspects/ui/desktop-shells/`, alongside `ui.desktop-shells.metadata`
which tracks active shells (`activeShells`) for compositor keybinds and conflict
checks.

| Namespace / Aspect | Status | Aggregator | Purpose |
|---|---|---|---|
| `noctalia` | Recommended (v5 beta) | `noctalia.full` | Noctalia v5 (`noctalia-dev/noctalia/cachix`), bar, Niri binds, settings, avatar support. |
| `noctalia-shell` | Legacy (v4) | `noctalia-shell.full` | Pinned legacy v4 shell, bar, Niri binds, official plugins. |
| `dms` | Alternative | `dms.full` | DankMaterialShell (`stable`), systemd service, session settings, plugins, Niri layout/binds. |
| `den.aspects.ui.desktop-shells.metadata` | Internal helper | — | Exposes read-only `user.settings.ui.desktop-shells.metadata.activeShells`. |

<!-- toc -->

- [Enabling](#enabling)
- [Noctalia (v5)](#noctalia-v5)
  * [Avatar and `repoRoot` requirement](#avatar-and-reporoot-requirement)
  * [Bar opt-out and persistence](#bar-opt-out-and-persistence)
- [DankMaterialShell (`dms`)](#dankmaterialshell-dms)
- [Noctalia Shell (legacy v4)](#noctalia-shell-legacy-v4)
- [Conflict managers and Niri integration](#conflict-managers-and-niri-integration)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

Pick **one** shell namespace in your user aspect:

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  noctalia.full
];
```

Or pick individual sub-aspects (for example `noctalia.entry` + `noctalia.niri`
+ `noctalia.settings._` while omitting `noctalia.bar` to use Waybar instead).

## Noctalia (v5)

`noctalia.settings` exposes `user.settings.noctalia.settings`:

| Setting | Default | Purpose |
|---|---|---|
| `overrides` | `{}` | Attrset recursively merged over Noctalia's default `programs.noctalia.settings`. |
| `avatarFilename` | `".face"` | Filename inside `${user.repoRoot}/assets/users/${user.userName}/` used for `shell.avatar_path`. |

```nix
# modules/users/<user>/entry/<user>.nix
settings.noctalia.settings = {
  avatarFilename = "avatar.png";
  overrides = {
    theme.mode = "dark";
    showDock = true;
  };
};
```

### Avatar and `repoRoot` requirement

Place your avatar image file at:

```text
assets/users/<username>/<avatarFilename>
```

Because `noctalia.settings` interpolates `${user.repoRoot}/assets/users/...`,
`repoRoot` **must** be set on the host or primary user when `noctalia.settings`
is included.

### Bar opt-out and persistence

- If `noctalia.bar` is **not** included, `noctalia.entry` disables Noctalia's
  default bar (`bar.default.enabled = false`) automatically so another bar such
  as Waybar can be used.
- `noctalia.entry` persists `.local/state/noctalia/clipboard`,
  `.local/state/noctalia/{.setup-complete,screen_time.json}`, and
  `.cache/noctalia/{location,shell-state,weather}.json`.

## DankMaterialShell (`dms`)

`dms.session` exposes `user.settings.dms.session.additionalSettings` (default
`{}`), recursively merged over the night-mode/session defaults passed to
`programs.dank-material-shell.session`:

```nix
settings.dms.session.additionalSettings = {
  currentThemeName = "gruvbox";
  showDock = true;
};
```

`dms.entry` enables `programs.dank-material-shell.systemd.enable = true` so
`dms restart` works cleanly.

## Noctalia Shell (legacy v4)

`noctalia-shell` is pinned to the legacy v4 branch. `noctalia-shell.nplugins.official`
enables `battery-actions`, `clipper`, `polkit-agent`, and `keybind-cheatsheet`
from `noctalia-plugins` and persists `.config/noctalia/plugins` so plugins do
not re-appear in the bar after restarting.

## Conflict managers and Niri integration

- **Launcher conflict (`ui.launchers.conflict-manager`):** each shell's `.niri`
  sub-aspect claims `Mod+Space` and includes `ui.launchers.conflict-manager`,
  which **asserts** that at most one launcher (`noctalia.niri`,
  `noctalia-shell.niri`, `dms.niri`, or `ui.launchers.vicinae`) is active.
- **Bar conflict (`ui.bars.conflict-manager`):** including multiple bars
  (`noctalia.bar`, `noctalia-shell.bar`, `dms.bar`, `ui.bars.waybar`) emits an
  evaluation **warning**.
- **System binds (`niri.binds.system`):** reads
  `ui.desktop-shells.metadata.activeShells` and omits media/brightness/power
  binds whenever any shell `.niri` aspect is active.

## Caveats

- **Do not combine `noctalia.niri` (or `dms.niri`) with `vicinae`.** Both claim
  `Mod+Space` and trigger the launcher conflict assertion; omit `.niri` if you
  want a standalone launcher instead.
- **Noctalia and `waybar` MPRIS:** `ui.bars.waybar` omits `mpris` and
  `playerctld` when `noctalia.entry` is present (see
  [waybar.md](../bars/waybar/waybar.md)).
