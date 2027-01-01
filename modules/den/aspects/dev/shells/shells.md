# Shells (`dev.shells`)

Aspects under `modules/den/aspects/dev/shells/` manage available interactive
shells, persistence of shell history, `nix-your-shell` integration, and the
user's login shell.

| Aspect | Purpose |
|---|---|
| `den.aspects.dev.shells` | Tracks `activeShells`, configures `defaultShell`, includes `default-shell-setter`, and falls back to `bash` if no shell is included. Every user has it. |
| `den.aspects.dev.shells.default-shell-setter` | Sets `user.shell`, enables every included shell on NixOS, and enables `programs.nix-your-shell`. |
| `den.aspects.dev.shells.bash` | Enables `bash` and persists `.bash_history`. |
| `den.aspects.dev.shells.fish` | Enables `fish` (plugins, `bat`/`eza`/`batman` aliases, `nix-your-shell`) and persists `.local/share/fish/fish_history`. |
| `den.aspects.dev.shells.nushell` | Enables `nushell` with `carapace` completions, session variable export, `nix-your-shell`, optional `zellij` auto-attach, and `.config/nushell/history.txt` persistence. |

<!-- toc -->

- [Choosing shells](#choosing-shells)
- [Nushell integrations](#nushell-integrations)
- [Caveats](#caveats)

<!-- tocstop -->

## Choosing shells

Include the shells you want, such as `den.aspects.dev.shells.fish`. Every user already has
`dev.shells` itself, which provides `settings.dev.shells.defaultShell`: the login shell. It defaults to the
alphabetically first shell you include.

If you include **no** shell at all, `dev.shells` includes the host's fallback shell for you: bash, unless
its entry sets another one:

```nix
den.hosts.x86_64-linux.<host>.dev.shells.fallback = "fish";
```

This is an option of the host itself and not under `settings`, which only has the settings of included
aspects. This one decides what gets included.

## Nushell integrations

`dev.shells.nushell` pulls in three subaspects:

- `nushell.completions` — completes through `carapace` (which bridges to zsh, fish
  and bash completions), with `zoxide` answering for its own commands.
- `nushell.export-home-variables` — bridges Home Manager session variables into
  Nushell (`loadSessionVariables = true`).
- `nushell.zellij` — when `den.aspects.dev.terminal.zellij` is also included,
  honours `user.settings.dev.terminal.zellij.{autoAttach, autoExit}` to
  auto-attach a Zellij session (skipping Kitty's `KITTY_QUICK_ACCESS` popup).

## Caveats

- **Every shell in `activeShells` is enabled on NixOS too.** `default-shell-setter`
  sets `programs.<shell>.enable = true` in NixOS so `/etc/shells` and login
  chsh validation accept the user's `user.shell`.
- **`fish` aliases shadow `cat`, `ls`, `man`.** `fish` aliases them to `bat`,
  `eza`, and `batman`.
