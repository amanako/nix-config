# Included

Here is a table representing software along with its functionality whose aspects can be found in [`modules/den/aspects`](../modules/den/aspects).
Refer to these as it will be updated from time to time to conform to overall design.

<div align="center">

**Shell & Terminal**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Terminal | [kitty] |
| Shell | [bash] / [fish] / [nushell] |
| Terminal Multiplexer | [zellij] |
| Shell Prompt | [starship] |

**Core — Editors & Files**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| File Editor | [neovim] (native and [nixvim]) / [helix] |
| File Manager | [yazi] / [thunar] |

**Desktop**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Window Manager | [niri] |
| Status Bar | [waybar] |
| Browser | [zen-browser] |
| Document Viewer | [zathura] / [pdf-cli] |
| Input Method | [fcitx5] ([mozc]) |
| Wallpaper Manager| [awww] |
| Notifications | [dunst] |
| Application Launcher | [vicinae] |
| Media Player | [mpv] |
| Desktop Environment | [noctalia] (v5 beta) |
| Desktop Shell | [noctalia-shell] (legacy v4) / [dms] |

**Boot, Disks & Layout**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Display Manager | [ly] / [lemurs] |
| Boot Loader | [limine] (with optional Secure Boot via [sbctl]) |
| Boot Splash | [plymouth] |
| Memory / Disk Layout | btrfs (unencrypted by default, [luks] optional) via [disko] + [impermanence] + [zram] |

**System / Nix**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Nix Implementation | [lix] |
| Nix CLI Helper | [nh] |
| Binary Cache Server | [harmonia] |
| Misc (bleeding-edge) | [chaotic-nyx] |

**Self-hosted Services & Networking**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Git Forge | [forgejo] |
| Book Server & Sync | [calibre-web] + [syncthing] |
| Flashcard Sync | [anki] sync server |
| Backups | [restic] |
| Monitoring & Dashboards | [prometheus] (`node_exporter`) + [grafana] |
| DNS & DHCP | [pi-hole] |
| Mesh VPN & Exposures | [tailscale] (Serve / Funnel) |
| Public Tunnels | [cloudflared] |

**Hardware**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Power / Battery | [tlp] / [thermald] / [power-profiles-daemon] / [auto-cpufreq] |
| Board Support | [nixos-raspberrypi] (plus USB-C gadget Ethernet tether) |
| Networking & Audio | [iwd] / NetworkManager / [pipewire] / Bluetooth |

**Dev tooling**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Fuzzy Finder | [fzf] |
| Cat Replacement | [bat] |
| LS Replacement | [eza] |
| CD Replacement | [zoxide] |
| Directory Env | [direnv] / [direnv-instant] |
| VCS | [git] / [jujutsu] |
| AI Coding Agent | [vix] / [opencode] |
| Cross-arch Emulation | `binfmt_misc` (`aarch64-linux` via QEMU) |
| Nix Search Index | [nix-index-database] |
| Theme Framework | [stylix] |

**Security**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Secret Management | [sops-nix] (host + user) |
| Remote Access & Keys | OpenSSH / [gnupg] |

**Utility**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Memorization | [anki] |
| Local File Share | [localsend] |
| System / Network TUIs | [btop] / [bluetui] / [wifitui] |
| YouTube TUI | [youtube-tui] |

**Gaming & Sandboxing**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Game Launchers | [steam] / [lutris] ([gamescope]) |
| Flatpaks | [declarative-flatpak] ([sober]) |
| Gaming Optimizations | [nix-gaming] |

**Kernel**

| Functionality | Software |
|:----------------:|:---------------------------------------------------------------------:|
| Optimized Kernel | [cachyos-kernel] |

</div>

[anki]: https://apps.ankiweb.net
[auto-cpufreq]: https://github.com/AdnanHodzic/auto-cpufreq
[awww]: https://codeberg.org/LGFae/awww
[bash]: https://www.gnu.org/software/bash
[bat]: https://github.com/sharkdp/bat
[bluetui]: https://github.com/pythops/bluetui
[btop]: https://github.com/aristocratos/btop
[cachyos-kernel]: https://github.com/xddxdd/nix-cachyos-kernel
[calibre-web]: https://github.com/janeczku/calibre-web
[chaotic-nyx]: https://github.com/chaotic-cx/nyx
[cloudflared]: https://developers.cloudflare.com/tunnel/
[declarative-flatpak]: https://github.com/in-a-dil-emma/declarative-flatpak
[direnv]: https://direnv.net
[direnv-instant]: https://github.com/nix-community/nix-direnv
[disko]: https://github.com/nix-community/disko
[dms]: https://danklinux.com/
[dunst]: https://dunst-project.org
[eza]: https://github.com/eza-community/eza
[fcitx5]: https://fcitx-im.org/wiki/Fcitx_5
[fish]: https://fishshell.com
[forgejo]: https://forgejo.org
[fzf]: https://github.com/junegunn/fzf
[gamescope]: https://github.com/ValveSoftware/gamescope
[git]: https://git-scm.com
[gnupg]: https://gnupg.org
[grafana]: https://grafana.com
[harmonia]: https://github.com/nix-community/harmonia
[restic]: https://restic.net
[helix]: https://helix-editor.com
[impermanence]: https://github.com/nix-community/impermanence
[iwd]: https://iwd.wiki.kernel.org
[jujutsu]: https://github.com/jj-vcs/jj
[kitty]: https://sw.kovidgoyal.net/kitty
[lemurs]: https://github.com/coastalwhite/lemurs
[limine]: https://github.com/Limine-Bootloader/Limine
[lix]: https://lix.systems
[localsend]: https://localsend.org
[luks]: https://gitlab.com/cryptsetup/cryptsetup
[lutris]: https://lutris.net
[ly]: https://codeberg.org/fairyglade/ly
[mozc]: https://github.com/google/mozc
[mpv]: https://mpv.io
[neovim]: https://neovim.io
[nh]: https://github.com/viperML/nh
[niri]: https://niri-wm.github.io/niri
[nix-gaming]: https://github.com/fufexan/nix-gaming
[nix-index-database]: https://github.com/nix-community/nix-index-database
[nixos-raspberrypi]: https://github.com/nvmd/nixos-raspberrypi
[nixvim]: https://github.com/nix-community/nixvim
[noctalia]: https://noctalia.dev
[noctalia-shell]: https://github.com/noctalia-dev/noctalia/tree/legacy-v4
[nushell]: https://www.nushell.sh
[opencode]: https://opencode.ai
[pdf-cli]: https://github.com/pdf-cli/pdf-cli
[pi-hole]: https://pi-hole.net
[pipewire]: https://pipewire.org
[plymouth]: https://www.freedesktop.org/wiki/Software/Plymouth/
[power-profiles-daemon]: https://gitlab.freedesktop.org/upower/power-profiles-daemon
[prometheus]: https://prometheus.io
[sbctl]: https://github.com/Foxboron/sbctl
[sober]: https://sober.vinegarhq.org
[sops-nix]: https://github.com/Mic92/sops-nix
[starship]: https://starship.rs
[steam]: https://store.steampowered.com
[stylix]: https://github.com/nix-community/stylix
[syncthing]: https://syncthing.net
[tailscale]: https://tailscale.com
[thermald]: https://github.com/intel/thermal_daemon
[thunar]: https://docs.xfce.org/xfce/thunar/start
[tlp]: https://linrunner.de/tlp
[vicinae]: https://vicinae.com
[vix]: https://github.com/get-vix/vix
[waybar]: https://github.com/Alexays/Waybar
[wifitui]: https://github.com/shazow/wifitui
[yazi]: https://yazi-rs.github.io
[youtube-tui]: https://github.com/dertuxmalwieder/youtube-tui
[zathura]: https://pwmt.org/projects/zathura
[zellij]: https://zellij.dev
[zen-browser]: https://github.com/0xc000022070/zen-browser-flake
[zoxide]: https://github.com/ajeetdsouza/zoxide
[zram]: https://docs.kernel.org/admin-guide/blockdev/zram.html
