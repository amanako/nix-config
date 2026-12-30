# Integrations

What aspects do when another one is there too. None of these needs the other: without it, the
aspect works on its own and leaves the extra out. An aspect that can't work without another
includes it instead.

<!-- toc -->

- [For users](#for-users)
- [For hosts](#for-hosts)
- [Adding one](#adding-one)

<!-- tocstop -->

## For users

| Aspect | Together with | What changes |
|---|---|---|
| `ui.bars.waybar` | `extra.stylix` | Its colours. Otherwise it uses a palette of its own. |
| | `utilities.btop`, `.bluetui`, `.wifitui` | Clicking the matching module opens the program. |
| | `noctalia.entry` | Leaves media controls to noctalia. |
| `niri.*`, `dms.niri` | `extra.stylix` | Border and highlight colours. |
| `dev.terminal.kitty` | `niri.full` | `Mod+W` opens the quick-access terminal. |
| | `dev.tools.git` | kitty's git integration. |
| `ui.launchers.vicinae` | `niri.full` | `Mod+Space` toggles the launcher. |
| `utilities.fcitx5` | `niri.full` | Starts with niri. |
| `zen-browser.entry` | `niri.full` | Starts with niri if it is the preferred browser. |
| `dev.tools.direnv-instant` | `dev.terminal.kitty` | Its kitty integration. |
| `dev.shells.nushell.zellij` | `dev.terminal.zellij` | Nushell starts in zellij, if its `autoAttach` is set. |
| `dev.terminal.yazi.plugins.starship` | `dev.tools.starship` | Shows the starship prompt. Does nothing without it. |
| `extra.gaming.steam` | `extra.gaming.optimizations` | SteamOS's platform optimizations. |
| | `extra.bleeding-edge.chaotic` | Proton-CachyOS instead of Proton-GE. |
| `dev.editors.helix` | `extra.bleeding-edge.chaotic` | Evil Helix, built from git. |
| `security.ssh` | `security.ssh.peers` | An alias for every host of the fleet with an SSH server. |

## For hosts

| Aspect | Together with | What changes |
|---|---|---|
| `core.nix.nh.deploy-target` | `security.tailscale` | A deploy doesn't restart Tailscale, which could cut its own connection. |
| `core.hardware`, `extra.performance.cachyos-kernel` | `core.hardware.facter` | Device type, GPUs and CPU come from the hardware report. |
| `core.hardware.facter.modules` | `core.hardware.nvidia` | Leaves the graphics driver to it. |
| `security.sops` | `core.impermanence` | Looks for its key in the persistent directory. |
| Services with `hostSecrets` (`sys.grafana`, `sys.harmonia`, ...) | `security.sops` | Secrets come from this repository instead of a file you name. |
| `sys.prometheus`, `.node-exporter` | `security.tailscale` | Metrics are fetched over the tailnet, with no port opened. |
| `sys.restic.client.btrfs-snapshot` | `core.impermanence` | Snapshots the persistent directory by default. |
| `sys.harmonia` | `core.nix.fleet-caches` on other hosts | They use it as a binary cache. |

Any aspect can also list what to keep (`persistHost`, `persistUser`), style (`stylixHMSettings`,
`stylixNixOSSettings`) or leave out of backups (`backupExcludeHost`, `backupExcludeUser`). That only
has an effect with `core.impermanence`, `extra.stylix` or `sys.restic.client`.

Some aspects exclude each other instead, and the build says so: two bars or two launchers
(`noctalia`, `noctalia-shell` and `dms` bring their own), or Forgejo exposed through both Cloudflare and Tailscale.

## Adding one

In order of preference:

1. Contribute to a quirk the other aspect collects, like `niriSettings`. Nothing happens if nobody
   reads it.
2. Read what the other aspect produces, with a fallback: `lib.attrByPath [...] fallback config`,
   as waybar does for stylix.
3. Set an option only if the other aspect declares it: `lib.optionalAttrs (options.<path> ? <name>)`,
   as steam does. `lib.mkIf` isn't enough, since the option has to exist either way.
4. Ask whether the aspect is included (see `amanako.lib.includesAspect` in [AGENTS.md](../AGENTS.md)).

Then add a row above. To make sure the aspect still works alone, add it to the
`without-integrations` probe in `modules/checks/probes.nix`.
