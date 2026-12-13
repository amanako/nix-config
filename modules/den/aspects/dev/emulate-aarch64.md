# aarch64 emulation (`dev.emulate-aarch64`)

`den.aspects.dev.emulate-aarch64` registers `aarch64-linux` via `binfmt_misc`
when included on a non-`aarch64-linux` host, allowing x86_64 machines to build
`aarch64-linux` packages and enter `aarch64` chroots (for example during
`nixos-install` or `nixos-enter` for a Raspberry Pi).

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.dev.emulate-aarch64
];
```

| Setting | Default | Purpose |
|---|---|---|
| `chrootSupport` | `true` | Sets `preferStaticEmulators` and `registrations.aarch64-linux.fixBinary` so QEMU works inside chroots/containers. |

```nix
# Disable chroot support if the host only builds aarch64 packages and never runs chroots:
settings.dev.emulate-aarch64.chrootSupport = false;
```

On hosts where `host.system == "aarch64-linux"`, the `nixos` block emits nothing.

## Caveats

- **Keep `chrootSupport = true` when installing a Raspberry Pi.** Without a
  static interpreter opened at registration time (`fixBinary`), `nixos-install`
  and `nixos-enter` fail inside the target `/mnt` chroot with `No such file`.
- **Slow for large builds.** Emulation is convenient for `disko` / `nixos-install`;
  for heavy builds prefer a native ARM host or remote builder.
