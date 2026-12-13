# Zellij terminal multiplexer

`den.aspects.dev.terminal.zellij` enables Zellij through Home Manager and
persists `.cache/zellij` so sessions can be revived across reboots or crashes.

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Nushell integration](#nushell-integration)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.dev.terminal.zellij
];
```

Settings under `user.settings.dev.terminal.zellij`:

| Setting | Default | Purpose |
|---|---|---|
| `autoAttach` | `false` | Automatically attach/create a Zellij session when starting a shell. |
| `autoExit` | `false` | Exit the parent shell when Zellij exits. Read-only (`false`) while `autoAttach = false`. |

```nix
settings.dev.terminal.zellij = {
  autoAttach = true;
  autoExit = true;
};
```

## Nushell integration

When both `dev.terminal.zellij` and `dev.shells.nushell` are included,
`dev.shells.nushell.zellij` reads `autoAttach` and `autoExit` and runs
`zellij attach -c` on interactive Nushell startup — except when already inside
Zellij (`ZELLIJ`) or inside Kitty's quick-access terminal (`KITTY_QUICK_ACCESS`).

## Caveats

- **`autoExit` is read-only unless `autoAttach = true`.** Setting `autoExit`
  while `autoAttach = false` fails evaluation.
