# Creates a btrfs subvolume unless it exists, and mounts it if asked to.
# persist-migrate feeds this to bash on the machine being migrated, so it only
# uses what that machine has installed.
# Usage: <device> <subvolume> <mount point> <mount: 0 or 1> <dry run: 0 or 1>
# Exits with 3 if all went well, but /nix still has to be filled.
export PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin
device=$1 rel=${2#/} mount_point=$3 mount=$4 dry=$5

fail() {
  echo "$mount_point: $1 (--no-bootstrap skips this step)" >&2
  exit 1
}

# The top level always exists.
[[ -n "$rel" ]] || exit 0

# Guard against paths escaping the temporary mount.
[[ "/$rel/" != *//* && "/$rel/" != */../* ]] || fail "unsafe subvolume path: $rel"
[[ -e "$device" ]] || fail "$device doesn't exist"

# Mounting the top level makes paths match `subvol=` in fstab.
top=$(mktemp -d /tmp/persist-migrate.XXXXXX)
unfinished=0 backup=""
cleanup() {
  # A half-filled subvolume would look finished to the next run.
  if [[ "$unfinished" == 1 ]]; then
    echo "$mount_point: failed, undoing" >&2
    btrfs subvolume delete "$target" >&2
    if [[ -n "$backup" ]]; then mv -- "$backup" "$target"; fi
  fi
  if mountpoint -q "$top"; then umount "$top"; fi
  rmdir "$top"
}
trap cleanup EXIT
mount -t btrfs -o subvolid=5 "$device" "$top"
target="$top/$rel"

# Makes the mount point lead to the subvolume. Without this, files copied there
# would end up in the running root instead, and be missing after the reboot.
mount_subvolume() {
  local wanted current
  [[ "$mount" == 1 ]] || return 0

  # Equal if it is mounted, or if the top level itself is the running root.
  wanted=$(stat -c %d:%i -- "$target")
  current=$(stat -c %d:%i -- "$mount_point" 2>/dev/null || true)
  [[ "$current" != "$wanted" ]] || return 0

  # Mounting over the running store would hide it.
  [[ "$mount_point" != /nix ]] || fail "isn't the subvolume /$rel, and can't be replaced while the system runs"
  if mountpoint -q "$mount_point"; then fail "something else is mounted there"; fi

  if [[ "$dry" == 1 ]]; then
    echo "would mount $mount_point (subvol=/$rel)"
    return 0
  fi
  if [[ -d "$mount_point" && -n "$(ls -A -- "$mount_point")" ]]; then
    echo "$mount_point: hiding what this directory contains until the next reboot" >&2
  fi
  mkdir -p -- "$mount_point"
  mount -t btrfs -o "subvol=/$rel" "$device" "$mount_point"
  echo "mounted $mount_point (subvol=/$rel)"
}

# The root starts empty, as impermanence wants it, so nothing is copied into it.
if [[ "$mount_point" == / ]]; then
  if btrfs subvolume show "$target" >/dev/null 2>&1; then
    echo "subvolume ok: / (subvol=/$rel)"
  elif [[ -e "$target" ]]; then
    fail "/$rel is a plain directory. If the system runs from the top level of the disk, it is root's home, and moving the system into subvolumes needs a live USB"
  elif [[ "$dry" == 1 ]]; then
    echo "would create subvolume / (subvol=/$rel), left empty"
  else
    btrfs subvolume create "$target"
  fi
  exit 0
fi

if btrfs subvolume show "$target" >/dev/null 2>&1; then
  echo "subvolume ok: $mount_point (subvol=/$rel)"
  mount_subvolume
  if [[ "$mount_point" == /nix && ! -e "$target/store" ]]; then exit 3; fi
  exit 0
fi

# The store isn't state: installing the system recreates it. A plain directory
# can't be replaced either, as the system runs from it.
if [[ "$mount_point" == /nix ]]; then
  if [[ -e "$target" ]]; then
    echo "skipped /nix: a plain directory, in use by the running system"
  elif [[ "$dry" == 1 ]]; then
    echo "would create subvolume /nix (subvol=/$rel), left empty"
  else
    mkdir -p -- "$(dirname "$target")"
    btrfs subvolume create "$target"
    mount_subvolume
  fi
  exit 3
fi

# What the subvolume starts with: the plain directory in its place, or else what
# the running system has at the mount point, such as /home inside the old root.
source=""
if [[ -e "$target" ]]; then
  source="$target"
elif [[ -d "$mount_point" && -n "$(ls -A -- "$mount_point")" ]]; then
  source="$mount_point"
fi

if [[ "$dry" == 1 ]]; then
  echo "would create subvolume $mount_point (subvol=/$rel)"
  [[ -z "$source" ]] || echo "would copy the current contents of $mount_point into it"
  exit 0
fi

if [[ "$source" == "$target" ]]; then
  backup="$target.persist-migrate-old"
  [[ ! -e "$backup" ]] || fail "backup exists: /$rel.persist-migrate-old"
  mv -- "$target" "$backup"
  source="$backup"
fi

mkdir -p -- "$(dirname "$target")"
btrfs subvolume create "$target"
unfinished=1
if [[ -n "$source" ]]; then
  # cp shares the data instead of duplicating it where possible. rsync then adds
  # whatever is missing or changed meanwhile, and reports what can't be copied.
  cp -a --reflink=auto --one-file-system -- "$source/." "$target/" 2>/dev/null || true
  status=0
  rsync -aHAX --numeric-ids --one-file-system "$source/" "$target/" || status=$?
  # 24: files vanished while copying, which is normal on a running system.
  [[ "$status" == 0 || "$status" == 24 ]] || exit "$status"
fi
unfinished=0

if [[ -n "$backup" ]]; then
  echo "copied the old contents; remove /$rel.persist-migrate-old by hand"
elif [[ -n "$source" ]]; then
  echo "copied $mount_point; changes made there from now on until the reboot are left behind"
fi
mount_subvolume
