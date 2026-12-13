# awww wallpaper manager

`den.aspects.ui.wallpaper-managers.awww` runs [awww] as a user service and
rotates a random wallpaper from the `wallpapers` flake input on a systemd timer.
It is a **user** aspect: include it from a user aspect, not a host.

The aspect consists of two pieces:

| Aspect | Purpose |
|---|---|
| `ui.wallpaper-managers.awww` | `awww-daemon` user service plus the rotation timer. |
| `ui.wallpaper-managers.awww.script` | The rotation script, its package, and `persistUser`. |

Including `awww` includes `awww.script`.

<!-- toc -->

- [Enabling](#enabling)
- [Usage](#usage)
- [Script settings](#script-settings)
- [Service settings](#service-settings)
- [How the units fit together](#how-the-units-fit-together)
- [Persistence](#persistence)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

```nix
# modules/users/<user>/aspect/<user>.nix
den.aspects.<user>.awww = {
  includes = [
    den.aspects.ui.wallpaper-managers.awww
  ];
};
```

The aspect installs `pkgs.awww` and the rotation script, enables the
`awww-daemon` and `<label>.timer` user units, and starts one rotation when the
daemon comes up.

## Usage

Settings live under `user.settings.ui.wallpaper-managers.awww`, split into
`script.*` and `service.*`:

```nix
settings.ui.wallpaper-managers.awww = {
  script.args = [
    "--transition-type wave"
    "--resize=fit"
  ];

  service.interval = "2h";
};
```

The rotation service is also runnable by hand:

```bash
systemctl --user start awww-randomizer.service
# or, while exposePackage is true:
awww-randomizer
```

The script calls `awww img <args> <random image>`, so it needs a running
`awww-daemon` (the unit dependency starts one).

## Script settings

`user.settings.ui.wallpaper-managers.awww.script`:

| Setting | Default | Purpose |
|---|---|---|
| `label` | `"awww-randomizer"` | Name of the generated script package (and the default service label). |
| `args` | `[]` | Extra arguments appended to `awww img`. |
| `exposePackage` | `true` | Add the script package to `home.packages`. |

`args` is joined with spaces and passed before the image path. Useful values
are documented in [awww]'s usage section, for example transition type and
resize mode.

`exposePackage = false` removes the script from `home.packages` but keeps the
systemd service; `pkgs.awww` itself is always installed so the daemon works.

The image directory is **not configurable**: the script hardcodes
`inputs.wallpapers.outPath` and picks a random file with the extensions
`.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, or `.bmp`. To use your own wallpapers,
either add them to that flake input or override the script package with your own
`systemd.user.services.<label>`.

## Service settings

`user.settings.ui.wallpaper-managers.awww.service`:

| Setting | Default | Purpose |
|---|---|---|
| `label` | `script.label` | Name of the rotation service and timer. |
| `interval` | `"30min"`, or `null` when `calendar` is set | systemd `OnUnitActiveSec`. |
| `calendar` | `null` | systemd `OnCalendar`. |

With both set, the timer fires when **either** condition matches. Setting
`interval = null` and `calendar = null` produces a timer with no trigger (it
never fires); keep at least one.

```nix
settings.ui.wallpaper-managers.awww.service = {
  interval = null;
  calendar = "hourly";
};
```

## How the units fit together

Three user units cooperate:

| Unit | Defined by | Behavior |
|---|---|---|
| `awww-daemon.service` | `awww` aspect | Starts `awww-daemon`, then starts `<service.label>.service` once. |
| `<service.label>.service` | `script` aspect | `oneshot`; runs the rotation script. |
| `<service.label>.timer` | `awww` aspect | `BindsTo`/`Wants` the daemon; fires the service on schedule. |

The daemon and timer are bound to `graphical-session.target`: `PartOf` stops the
daemon when the graphical session ends, and `BindsTo` on the timer stops the
timer with the daemon. This matters on a compositor like Niri, where returning
to the greeter ends the user session; without it, the daemon would outlive the
session and keep the user manager busy.

Because the daemon and timer names are fixed (`awww-daemon`), only one awww
aspect instance can be active per user.

## Persistence

`awww.script` persists `.cache/awww` through `persistUser`. awww caches decoded
images there, so keeping it reduces work after a reboot. Playlist or state
outside that directory is not preserved.

## Caveats

- **Random, not sequential.** Every trigger picks an independent random image;
  there is no remembering of the previous one, so the same wallpaper can repeat
  back-to-back.
- **`calendar` and `interval` both being set means "either".** To get only the
  calendar, set `interval = null` explicitly (the default already does this once
  `calendar` is non-null).
- **Changing `script.label` after deployment leaves the old unit behind.** The
  old service/timer is no longer declared but its timer state may linger until
  the next manual `systemctl --user disable --now <old>.timer`.
- **Two instances collide.** `awww-daemon` is a fixed unit name, so do not
  include the aspect twice with different labels for one user.

[awww]: https://codeberg.org/LGFae/awww
