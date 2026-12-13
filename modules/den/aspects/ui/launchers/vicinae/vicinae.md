# Vicinae launcher (`ui.launchers.vicinae`)

`den.aspects.ui.launchers.vicinae` enables [Vicinae] as a systemd user service
with Wayland layer-shell support (`USE_LAYER_SHELL = 1`), binds `Mod+Space` in
Niri (`vicinae toggle`), writes `xdg-terminals.list` from
`user.preferences.effective.term` so terminal apps launch in your preferred
terminal, and persists clipboard/database state.

`den.aspects.ui.launchers.vicinae.extensions` adds extensions from the
`vicinae-extensions` flake input (currently `nix`).

<!-- toc -->

- [Enabling](#enabling)
- [Persistence](#persistence)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.ui.launchers.vicinae
  den.aspects.ui.launchers.vicinae.extensions
];
```

## Persistence

`vicinae` declares via `persistUser`:

- directories: `.cache/vicinae`, `.local/share/vicinae`
- files: `.local/state/vicinae/onboarding.json`

## Caveats

- **Conflicts with desktop-shell launchers.** `vicinae` includes
  `ui.launchers.conflict-manager`, which asserts that no desktop shell `.niri`
  launcher (`noctalia.niri`, `noctalia-shell.niri`, `dms.niri`) is active for
  the same user.
- **Binary cache:** `vicinae` registers `vicinae.cachix.org` in
  `flake-file.nixConfig`.

[Vicinae]: https://vicinae.com
