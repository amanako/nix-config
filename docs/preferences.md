# User preferences (`user.preferences`)

Each user entry exposes a `preferences` submodule (`modules/den/schema/user/preferences.nix`)
as the single source of truth for default applications and the monospace font.
Keybinds, environment variables, desktop entries, and font settings across many
aspects read from it rather than hardcoding program names. The options are described
in that file.

`monofont` carries both `package` (an attrpath string, because `pkgs` is not in
scope in entries) and `name` (because one package can ship multiple families).
Update both halves together when changing the font.

<!-- toc -->

- [Fallback and binary resolution](#fallback-and-binary-resolution)
- [Automatic package installation (`preferences-installer`)](#automatic-package-installation-preferences-installer)
- [How aspects consume `preferences`](#how-aspects-consume-preferences)
- [Example](#example)

<!-- tocstop -->

## Fallback and binary resolution

`user.preferences.effective.<role>` resolves in two steps:

1. Use `preferences.<role>` if non-null, otherwise `preferences.fallbacks.<role>`.
2. Map that name through `preferences.binaries.<name>`, falling back to the
   name itself.

Consumers that only need a command to spawn (`niri.binds`, `waybar`, `vicinae`)
read `user.preferences.effective`, while aspects that match against a specific
program variant (`zen-browser`, `neovim`, `nixvim`, `helix`) read
`user.preferences.<role>`.

## Automatic package installation (`preferences-installer`)

`den.aspects.basic.preferences-installer` (included by the user schema)
installs `monofont.package` plus the nixpkgs package backing each role (honouring
`binaries` in reverse so e.g. `"nvim"` resolves `pkgs.neovim`).

- If a set preference is **not** a nixpkgs attribute (for example `"zen-twilight"`),
  it is skipped on the assumption an aspect provides it.
- If a **fallback** cannot be resolved in nixpkgs, evaluation throws.
- On hosts with `core.hardware.deviceType == "server"`, `preferences-installer`
  installs nothing (`home.packages = []`) so headless servers do not pull GUI
  browsers or terminals.

## How aspects consume `preferences`

To see what follows a preference, search for it:

```bash
grep -rn 'preferences' modules/den/aspects
```

> **Nixvim note:** when `editor = "nvim"` and `nixvim` is used, `preferences-installer`
> still adds plain `pkgs.neovim` to `home.packages`, so `nixvim.entry` uses
> `lib.hiPrio` on its wrapped package to win `bin/nvim`.

## Example

```nix
# modules/users/<user>/entry/<user>.nix
den.hosts.x86_64-linux.<host>.users.<user> = {
  isPrimaryUser = true;

  preferences = {
    editor = "nvim";
    term = "kitty";
    browser = "zen-twilight";
    fileManager = "yazi";

    monofont = {
      package = "nerd-fonts.victor-mono";
      name = "VictorMono Nerd Font";
    };
  };
};
```
