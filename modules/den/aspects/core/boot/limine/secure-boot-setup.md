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

Include the subaspect in the host aspect (it includes `core.boot.limine`
automatically):

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.core.boot.limine.with-secure-boot
];
```

Rebuild once before enrolling keys so `sbctl` and the signed bootloader hooks
are installed:

```bash
just rb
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

3. Create your local Secure Boot keys (stored under `/var/lib/sbctl`, which the
   aspect persists across reboots):

   ```bash
   sudo sbctl create-keys
   ```

4. Enroll your keys into the UEFI firmware. Pass `-m` (`--microsoft`) to keep
   Microsoft's UEFI CA certificates enrolled so option ROMs, GPUs, and dual-boot
   Windows setups continue to validate:

   ```bash
   sudo sbctl enroll-keys -m
   ```

5. Rebuild and install the signed Limine bootloader and UKIs/kernels:

   ```bash
   just rb
   ```

6. Reboot into UEFI firmware if Secure Boot did not activate automatically, verify
   **Secure Boot** is set to **Enabled / User Mode**, and boot normally.

## Verification

After rebooting:

```bash
sudo sbctl status
# Expect: Installed: ✓ sbctl is installed, Setup Mode: ✓ Disabled, Secure Boot: ✓ Enabled

sudo sbctl verify
```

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
