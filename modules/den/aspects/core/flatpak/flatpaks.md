# Flatpaks

| Aspect | Scope | Purpose |
|---|---|---|
| `den.aspects.core.flatpaks` | user | Enables Flatpak for the user and on their host (`declarative-flatpak`), configures Flathub, and persists state. |
| `den.aspects.core.flatpaks.sober` | user | Installs Sober (`org.vinegarhq.Sober`) from Flathub with Wayland session variables (includes `core.flatpaks`). |


## Enabling and adding packages

Include `core.flatpaks` (or a preset such as `core.flatpaks.sober`) in a user
aspect. It also enables Flatpak on the host (`provides.to-hosts`), which
`declarative-flatpak` requires.

Add extra Flatpak apps in a user aspect's `hm` block:

```nix
includes = [
  den.aspects.core.flatpaks
];

hm.services.flatpak.packages = [
  "flathub:app/org.vinegarhq.Sober//stable"
];
```

`core.flatpaks` configures the `flathub` remote automatically and sets
`runWithoutGui = false`.

## Persistence

Everything is installed per user, so only `.var/app` and `.local/share/flatpak` in
the home directory are persisted. Flatpaks installed system-wide by hand
(`/var/lib/flatpak`) are not.

## Caveats

- **First activation downloads from Flathub.** `declarative-flatpak` fetches
  configured remotes and packages during Home Manager activation (requires
  network access).
- **`sober` forces Wayland variables.** `core.flatpaks.sober` sets
  `GDK_BACKEND`, `SDL_VIDEODRIVER`, and `CLUTTER_BACKEND` to `"wayland"` in
  `home.sessionVariables` to work around X11 input issues in first-person
  games.
