# Secure Boot setup (Limine + sbctl)

`den.aspects.core.boot.limine.with-secure-boot` enables Limine Secure Boot
signing (`boot.loader.limine.secureBoot.enable = true`), installs `sbctl`,
forces `enableEditor = false`, and persists `/var/lib/sbctl` on impermanent
hosts.

<!-- toc -->

- [Enabling the aspect](#enabling-the-aspect)
- [Enrolling Secure Boot keys (step-by-step)](#enrolling-secure-boot-keys-step-by-step)
- [Verification](#verification)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling the aspect

Create the signing keys first. Without them, installing the bootloader fails with
`There are no sbctl secure boot keys present`:

```bash
sudo nix run nixpkgs#sbctl -- create-keys
```

On an impermanent host, also copy them to persistent storage, or they are gone after the next
reboot:

```bash
sudo mkdir -p <persistenceDir>/var/lib
sudo cp -a /var/lib/sbctl <persistenceDir>/var/lib/
```

Then include the subaspect in the host aspect (it includes `core.boot.limine`
automatically):

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.core.boot.limine.with-secure-boot
];
```

Rebuild and reboot, so that the signed bootloader is in place before the firmware checks it:

```bash
just rb
reboot
```

## Enrolling Secure Boot keys (step-by-step)

1. Put the firmware into **Setup Mode**:
   - Reboot into UEFI settings (`systemctl reboot --firmware-setup`).
   - Enable Secure Boot mode and **clear / delete existing platform keys** (PK,
     KEK, db) so Secure Boot enters **Setup Mode** (exact menu names vary by
     vendor; look under *Security → Secure Boot → Clear/Reset Keys*).
   - Save and boot back into NixOS.

2. Verify `sbctl` sees Setup Mode enabled:

   ```bash
   sudo sbctl status
   ```

   Expect `Setup Mode: Enabled` and `Secure Boot: Disabled`.

3. Enroll your keys into the UEFI firmware. Pass `-m` (`--microsoft`) to keep
   Microsoft's UEFI CA certificates enrolled so option ROMs, GPUs, and dual-boot
   Windows setups continue to validate:

   ```bash
   sudo sbctl enroll-keys -m
   ```

4. Reboot into UEFI firmware if Secure Boot did not activate automatically, verify
   **Secure Boot** is set to **Enabled / User Mode**, and boot normally.

## Verification

After rebooting:

```bash
sudo sbctl status
# Expect: Installed: ✓ sbctl is installed, Setup Mode: ✓ Disabled, Secure Boot: ✓ Enabled

sudo sbctl verify
```

`sbctl verify` lists the kernels as not signed. That is expected: only Limine is signed, and it checks the kernels
against checksums in its configuration, which is protected by the signature.

`bootctl status` (when systemd is installed) also reports `Secure Boot: enabled (user)`.

## Caveats

- **Back up or keep `/var/lib/sbctl` persisted.** On impermanent hosts, the
  aspect adds `/var/lib/sbctl` to `persistHost.directories`. Losing those keys
  means future generations cannot be signed for the enrolled firmware keys until
  you clear keys and re-enroll.
- **Boot menu kernel parameter editing is disabled.** `with-secure-boot` sets
  `enableEditor = lib.mkForce false` because an editable kernel command line
  would bypass Secure Boot integrity.
- **Dual-boot / vendor hardware.** Always pass `-m` to `sbctl enroll-keys`
  unless you are certain your hardware's UEFI drivers do not rely on Microsoft's
  third-party UEFI CA.
