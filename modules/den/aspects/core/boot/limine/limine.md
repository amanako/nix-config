# Limine bootloader

[Limine] is the UEFI bootloader used by desktop and laptop hosts.

| Aspect | Purpose |
|---|---|
| `den.aspects.core.boot.limine` | UEFI Limine bootloader, styling, `maxGenerations = 10`, wallpaper support. |
| `den.aspects.core.boot.limine.with-secure-boot` | Adds Secure Boot signing via `sbctl` (includes `core.boot.limine`). |

<!-- toc -->

- [Enabling](#enabling)
- [Wallpapers](#wallpapers)
- [Secure Boot and existing installations](#secure-boot-and-existing-installations)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.core.boot.limine
];
```

The aspect configures UEFI boot (`efiSupport = true`, `canTouchEfiVariables = true`),
caps generations to `10` to avoid filling `/boot`, enables `panicOnChecksumMismatch`,
and disables Stylix's `limine` target so Limine keeps its own theme.

## Wallpapers

`host.settings.core.boot.limine.wallpapers` accepts a list of `{ url, hash }`
records fetched via `pkgs.fetchurl` (when multiple are listed, Limine picks one
at random on boot):

```nix
# modules/hosts/<host>/entry/<host>.nix
settings.core.boot.limine.wallpapers = [
  {
    url = "https://w.wallhaven.cc/full/yq/wallhaven-yqg6r7.jpg";
    hash = "sha256-RI/KERuKYPLcIpjawRsElocoOtEcZy6UR/D4dqoLqSg=";
  }
];
```

To obtain `hash` for a new URL:

1. Add the entry with an empty `hash = "";` (or run `nix store prefetch-file <url>`).
2. Run a build (`just rb` or `nix --accept-flake-config build .#nixosConfigurations.<host>.config.system.build.toplevel`).
3. Copy the `got: sha256-...` value from the fixed-output derivation mismatch
   error into `hash`.

You can also tune `boot.loader.limine.style.wallpaperStyle` (e.g. `"centered"`)
in the host aspect's `nixos` block.

## Secure Boot and existing installations

- For Secure Boot (`den.aspects.core.boot.limine.with-secure-boot`) and `sbctl`
  key enrollment, see [secure-boot-setup.md](secure-boot-setup.md).
- For updating UEFI boot order on a machine with an existing bootloader, see
  [setup-for-existing-installations.md](setup-for-existing-installations.md).

## Caveats

- **UEFI only.** The aspect relies on an EFI System Partition mounted at `/boot`
  (see `docs/disks.md`).
- **Secure Boot disables the boot editor.** `limine.with-secure-boot` forces
  `enableEditor = false` as required upstream.

[Limine]: https://github.com/Limine-Bootloader/Limine
