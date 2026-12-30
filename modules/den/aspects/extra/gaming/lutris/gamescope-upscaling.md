# Gamescope upscaling in Lutris

Lutris runs games inside a bubblewrap FHS sandbox. Host NixOS libraries are not
visible to that sandbox, which is why enabling `programs.gamemode` alone leaves
Lutris reporting that no GameMode `.so` file was found, and why a host-level
`gamescope` is not enough for Lutris' feature detection.

The base aspect `den.aspects.extra.gaming.lutris` enables GameMode and rebuilds
`lutris` with gamemode's 64-bit and 32-bit client libraries inside the sandbox.
It also persists `~/.config/lutris` so per-game settings survive a reboot.

The opt-in subaspect `den.aspects.extra.gaming.lutris.with-gamescope` includes base and additionally:

- enables `programs.gamescope` on the host;
- places a `gamescope` wrapper inside the sandbox. It always selects FSR with
  the sharpness from
  `settings.extra.gaming.lutris.with-gamescope.upscale.fsrSharpness`, plus any
  configured `extraFlags`. It uses `gamescope_git` when the chaotic overlay is
  present, otherwise the regular `gamescope`;
- keeps `programs.gamescope.capSysNice` off, because bubblewrap strips
  `CAP_SYS_NICE` from nested gamescope, causing failures during execution (see #Troubleshooting).

## Upscaling a game

1. In Lutris, open the game's configuration and go to **System options**.
2. Under **Gamescope**, enable **Enable Gamescope**. Restart Lutris if the
   toggle is still greyed out.
3. Set **Game Resolution** to the resolution the (presumably old) game actually renders at,
   for example `1280x720` or `960x540`. This is the image that gets upscaled.
4. Leave **Output Resolution** at `Keep current` to use your display's native
   resolution, or set an explicit value such as `1920x1080`.
5. Set **Window Mode** to fullscreen if you want gamescope to take over the
   screen. The wrapper already selects FSR; a per-game **FSR Level** overrides
   the Nix-side sharpness.
6. Launch the game. `Super+F` toggles gamescope fullscreen if you need to escape.

Per-game fields are appended after the wrapper's flags, so a value set in Lutris
wins over the corresponding Nix-side default for that game.

## Troubleshooting

### `failed to inherit capabilities: Operation not permitted`

That error comes from `programs.gamescope.capSysNice = true` combined with a
bubblewrap FHS sandbox (Lutris or Steam). The sandbox strips `CAP_SYS_NICE`, so
gamescope aborts before starting. The gamescope subaspect therefore forces
`capSysNice = false`, also over the Steam aspect's `true`; the resulting "No CAP_SYS_NICE, falling
back to regular-priority compute and threads" warning is expected and harmless.

## Verifying GameMode

Start a game with **Enable Feral GameMode** checked, then run `gamemodelist`.
The game's PID should be listed. If it is not, check that the user systemd
service `gamemoded` is running (`systemctl --user status gamemoded`).
