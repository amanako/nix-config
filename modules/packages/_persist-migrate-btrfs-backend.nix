# btrfs backend for persist-migrate: creates subvolumes declared in
# `fileSystems` before any persistence directories are populated.
{
  self,
  name,
}: {
  usage = ''
    --no-bootstrap       Do not auto-create missing btrfs subvolumes.

    Before copying, btrfs mount points declared in the target generation
    are checked: a missing subvolume is created and the existing directory's
    contents are moved into it. Use --no-bootstrap to skip this step.
  '';
  decls = ''
        bootstrap=1

        # Ensure every btrfs subvolume declared by the target generation
        # actually exists. Uses a temporary top-level mount so paths match
        # fstab's subvol= exactly. A plain directory at that path has its
        # contents preserved via rsync before the old copy is removed.
        ensure_subvolumes() {
          # Read from the target generation's config. This runs after argument
          # parsing, so $host is available here.
          local subvol_mounts
          subvol_mounts=$(
            nix --accept-flake-config eval --json "${self}#nixosConfigurations.$host.config.fileSystems" \
              --apply 'fs: builtins.map (m: {
                mountPoint = m.mountPoint;
                device = m.device;
                subvol = builtins.replaceStrings ["subvol="] [""]
                  (builtins.head (builtins.filter (o: builtins.substring 0 7 o == "subvol=") (m.options or [])));
              }) (builtins.filter (m:
                m.mountPoint != "/" &&
                builtins.any (o: builtins.substring 0 7 o == "subvol=") (m.options or [])
              ) (builtins.attrValues fs))' \
              | jq -c '.'
          )

          local mount_point device subvol
          while IFS='|' read -r mount_point device subvol; do
            [[ -n "$mount_point" ]] || continue

            # The bootstrap script is quoted with <<'EOF' so that all shell
            # metacharacters stay literal: the script is interpreted by the
            # target shell (local bash, or bash on the remote host), never by
            # the shell building it here.
            local bootstrap_script
            bootstrap_script=$(cat <<'EOF'
            set -euo pipefail
            export PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin
            device=$1; rel=$2; mount_point=$3; dry=$4

            # Strip a leading "/" from `subvol=/home` to get the path below
            # the temporary top-level mount, and guard against absolute or
            # parent paths escaping that mount.
            rel=''${rel#/}
            [[ "$rel" != /* && "$rel" != ".." && "$rel" != ../* && "$rel" != */../* ]] || {
              echo "unsafe subvolume path: $rel" >&2
              exit 1
            }

            tmp_mount=$(mktemp -d /tmp/persist-migrate-btrfs.XXXXXX)
            mount "$device" "$tmp_mount" -o subvolid=0
            target="$tmp_mount/$rel"
            if btrfs subvolume show "$target" >/dev/null 2>&1; then
              echo "subvolume ok: $mount_point (subvol=/$rel)"
              umount "$tmp_mount"; rmdir "$tmp_mount"
              exit 0
            fi
            if [[ $dry == 1 ]]; then
              echo "would create subvolume $mount_point (subvol=/$rel)"
              umount "$tmp_mount"; rmdir "$tmp_mount"
              exit 0
            fi
            backup=""
            if [[ -e "$target" ]]; then
              backup="''${target}.persist-migrate-old"
              [[ ! -e "$backup" ]] || { echo "backup exists: $backup" >&2; exit 1; }
              mv -- "$target" "$backup"
            fi
            btrfs subvolume create "$target"
            if [[ -n "$backup" ]]; then
              rsync -aHAX --numeric-ids "$backup/" "$target/"
            fi
            umount "$tmp_mount"; rmdir "$tmp_mount"
            echo "created subvolume $mount_point (subvol=/$rel)"
            if [[ -n "$backup" ]]; then
              echo "copied contents from $backup; old copy kept for manual removal"
            fi
    EOF
            )

            if [[ -n "''${ssh_dest}" ]]; then
              local dry_arg=0
              ((dry == 1)) && dry_arg=1
              # Pass the script on stdin so no quoting layer can mangle it;
              # arguments still travel as separate, safely quoted words.
              printf '%s\n' "$bootstrap_script" | ssh -o BatchMode=yes "$ssh_dest" \
                "bash -s -- $(printf '%q' "$device") $(printf '%q' "$subvol") $(printf '%q' "$mount_point") $(printf '%q' "$dry_arg")"
            else
              bash -s -- "$device" "$subvol" "$mount_point" "$dry" <<<"$bootstrap_script"
            fi
          done < <(printf '%s' "$subvol_mounts" | jq -r '.[] | [.mountPoint, .device, .subvol] | join("|")')
        }
  '';
  args = ''
    --no-bootstrap)
      bootstrap=0
      ;;
  '';
  preflight = ''
    if ((bootstrap == 1)); then
      ensure_subvolumes
    fi
  '';
}
