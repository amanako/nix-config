# CachyOS kernel (`extra.performance.cachyos-kernel`)

`den.aspects.extra.performance.cachyos-kernel` swaps the host's kernel package
set using [nix-cachyos-kernel] (`overlays.pinned`) and registers the `lantian`
binary cache in `flake-file.nixConfig`.

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.extra.performance.cachyos-kernel
];

# modules/hosts/<host>/entry/<host>.nix
settings.extra.performance.cachyos-kernel = {
  variant = "bore";
  lto = true;
  uarch = "zen4";
};
```

| Setting | Default | Options | Purpose |
|---|---|---|---|
| `variant` | `"bore"` | `bore`, `latest`, `bmq`, `lts`, `hardened`, `deckify`, `rt-bore`, `server`, `rc`, `eevdf` | Kernel scheduler / flavor. |
| `lto` | `false` | `bool` | Use Clang+ThinLTO build (`-lto`). |
| `uarch` | `"generic"` | `generic`, `x86_64-v2`, `x86_64-v3`, `x86_64-v4`, `zen4` | CPU microarchitecture target. |

The selected `pkgs.cachyosKernels."linuxPackages-cachyos-<variant>[-lto][-<uarch>]"`
is assigned to `boot.kernelPackages`.

## Caveats

- **Verify CPU support before raising `uarch`.** Selecting `x86_64-v4` or
  `zen4` on an older CPU produces an unbootable kernel (`Illegal instruction`).
- **Keep `--accept-flake-config` enabled** so Nix uses the `cache.lantian.pub/lantian`
  substituter instead of compiling kernels locally.

[nix-cachyos-kernel]: https://github.com/xddxdd/nix-cachyos-kernel
