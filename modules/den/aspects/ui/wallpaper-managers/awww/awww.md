# awww wallpaper manager

`den.aspects.ui.wallpaper-managers.awww` runs [awww] as a user service and
rotates a random wallpaper from the `wallpapers` flake input on a systemd timer.
It is a **user** aspect: include it from a user aspect, not a host.

<!-- toc -->

- [Usage](#usage)
- [Using your own wallpapers](#using-your-own-wallpapers)
- [Schedule](#schedule)
- [How the units fit together](#how-the-units-fit-together)
- [Caveats](#caveats)

<!-- tocstop -->

## Usage

Change the wallpaper by hand with:

```bash
systemctl --user start awww-randomizer.service
# or, while exposePackage is true:
awww-randomizer
```

The script calls `awww img <args> <random image>`, so it needs a running
`awww-daemon` (the unit dependency starts one).

## Using your own wallpapers

The image directory is **not configurable**: the script hardcodes
`inputs.wallpapers.outPath` and picks a random file with the extensions
`.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, or `.bmp`. To use your own wallpapers,
either add them to that flake input or override the script package with your own
`systemd.user.services.<label>`.

## Schedule

`settings.ui.wallpaper-managers.awww.service` takes an `interval`, a `calendar`
expression, or both. With both set, the timer fires when **either** matches. Setting
`interval = null` and `calendar = null` produces a timer with no trigger (it
never fires); keep at least one.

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

## Caveats

- **Random, not sequential.** Every trigger picks an independent random image;
  there is no remembering of the previous one, so the same wallpaper can repeat
  back-to-back.
- **Changing `script.label` after deployment leaves the old unit behind.** The
  old service/timer is no longer declared but its timer state may linger until
  the next manual `systemctl --user disable --now <old>.timer`.
- **Two instances collide.** `awww-daemon` is a fixed unit name, so do not
  include the aspect twice with different labels for one user.

[awww]: https://codeberg.org/LGFae/awww
