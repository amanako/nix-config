# Flatpaks

| Aspect | Scope | Purpose |
|---|---|---|
| `den.aspects.core.flatpaks` | host + user | Enables Flatpak on both NixOS and Home Manager (`declarative-flatpak`), configures Flathub, and persists state. |
| `den.aspects.core.flatpaks.sober` | host + user | Installs Sober (`org.vinegarhq.Sober`) from Flathub with Wayland session variables (includes `core.flatpaks`). |


## Enabling and adding packages

Include `core.flatpaks` (or a preset such as `core.flatpaks.sober`) in a user
aspect. Note that `core.flatpaks` defines both `nixos` and `hm` blocks because
Home Manager's `declarative-flatpak` asserts that `services.flatpak.enable = true`
is also set on NixOS.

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

`core.flatpaks` declares persistence for both scopes:

- Host (`persistHost`): `/var/lib/flatpak`
- User (`persistUser`): `.var/app`, `.local/share/flatpak`

## Caveats

- **First activation downloads from Flathub.** `declarative-flatpak` fetches
  configured remotes and packages during Home Manager activation (requires
  network access).
- **`sober` forces Wayland variables.** `core.flatpaks.sober` sets
  `GDK_BACKEND`, `SDL_VIDEODRIVER`, and `CLUTTER_BACKEND` to `"wayland"` in
  `home.sessionVariables` to work around X11 input issues in first-person
  games.
