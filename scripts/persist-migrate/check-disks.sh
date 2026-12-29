# Checks that the host's new configuration finds its disks on this machine, before
# persist-migrate changes anything. persist-migrate feeds this to bash on that
# machine. With relabel, it names the partitions the configuration finds by a
# label they don't have yet, which changes nothing else on the disk.
# Usage: <relabel: 0 or 1> <dry run: 0 or 1> <mount point>|<device>|<fs type>|<subvolume>...
# Encrypted devices have the mount point `-`. Prints `<device>|<partition>` for each
# label it sets or would set, so later steps can use the partition meanwhile. Exits
# with 1 if anything needs fixing first.
export PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin
relabel=$1 dry=$2
shift 2

problems=0
problem() {
  echo "$1: $2" >&2
  problems=1
}

# What the running system has mounted there, without the btrfs subvolume.
mounted() {
  findmnt -nvo "$1" --mountpoint "$2" 2>/dev/null | tail -n 1 || true
}

declare -A partition_of=() label_of=() needed_by=() unmounted=()

for entry in "$@"; do
  IFS='|' read -r mount_point device fs_type _ <<<"$entry"
  [[ "$device" == /dev/* ]] || continue

  if [[ "$mount_point" == - ]]; then
    [[ -e "$device" ]] || problem "$device" "doesn't exist, but the configuration unlocks it at boot"
    continue
  fi

  current=$(mounted SOURCE "$mount_point")
  if [[ -e "$device" ]]; then
    # The name can belong to another disk, such as one to install from.
    if [[ -b "$current" && "$(realpath -- "$device")" != "$(realpath -- "$current")" ]]; then
      problem "$mount_point" "the configuration mounts $device, which is $(realpath -- "$device"), but this machine has $current there"
    fi
    continue
  fi

  label=${device#/dev/disk/by-partlabel/}
  if [[ "$label" == "$device" ]]; then
    problem "$mount_point" "$device doesn't exist"
    continue
  fi
  # Another mount point may show which partition this label belongs to.
  if [[ ! -b "$current" ]]; then
    unmounted[$label]+="${unmounted[$label]:+, }$mount_point"
    continue
  fi

  # Only rename what is clearly the same file system.
  kind=$(lsblk -dno TYPE -- "$current")
  current_fs=$(mounted FSTYPE "$mount_point")
  partition=$(realpath -- "$current")
  if [[ "$kind" != part ]]; then
    problem "$mount_point" "$device doesn't exist, and $current mounted there is a $kind, not a partition, so name it by hand"
  elif [[ "$current_fs" != "$fs_type" ]]; then
    problem "$mount_point" "$device doesn't exist, and $current mounted there is $current_fs, not $fs_type"
  elif [[ "${partition_of[$label]:-$partition}" != "$partition" ]]; then
    problem "$mount_point" "$device would have to name both ${partition_of[$label]} and $partition"
  elif [[ "${label_of[$partition]:-$label}" != "$label" ]]; then
    problem "$mount_point" "$partition would need the labels ${label_of[$partition]} and $label"
  else
    partition_of[$label]=$partition
    label_of[$partition]=$label
    needed_by[$label]+="${needed_by[$label]:+, }$mount_point"
  fi
done

for label in "${!unmounted[@]}"; do
  if [[ -z "${partition_of[$label]:-}" ]]; then
    problem "${unmounted[$label]}" "/dev/disk/by-partlabel/$label doesn't exist, and nothing mounted here shows which partition to name"
  fi
done

for label in "${!partition_of[@]}"; do
  partition=${partition_of[$label]}
  where=${needed_by[$label]}
  old=$(lsblk -dno PARTLABEL -- "$partition")
  if [[ "$(lsblk -dno PTTYPE -- "$partition")" != gpt ]]; then
    problem "$where" "$partition needs the label $label, which only GPT partition tables have"
    continue
  fi
  # Generations booting by the old name would stop booting, and they are the way back.
  if [[ -n "$old" ]] && grep -qsF "by-partlabel/$old" /proc/cmdline /etc/fstab /nix/var/nix/profiles/system-*-link/etc/fstab; then
    problem "$where" "$partition needs the label $label, but this system boots by its current one, $old. See \"Renaming labels without reinstalling\" in docs/disks.md"
    continue
  fi

  echo "/dev/disk/by-partlabel/$label|$partition"
  if [[ "$relabel" != 1 ]]; then
    problem "$where" "$partition needs the label $label (now: ${old:-none}), which --relabel sets"
  elif [[ "$dry" == 1 ]]; then
    echo "would name $partition $label (now: ${old:-none})" >&2
  else
    disk=/dev/$(lsblk -dno PKNAME -- "$partition")
    number=$(<"/sys/class/block/${partition##*/}/partition")
    sfdisk --quiet --no-reread --no-tell-kernel --part-label "$disk" "$number" "$label"
    # The links in /dev/disk follow what udev reads from the disk.
    udevadm trigger --action=change -- "$partition"
    udevadm settle
    if [[ -e "/dev/disk/by-partlabel/$label" ]]; then
      echo "named $partition $label (was: ${old:-none})" >&2
    else
      problem "$where" "named $partition $label, but /dev/disk/by-partlabel/$label didn't appear"
    fi
  fi
done

if ((problems == 0 && ${#partition_of[@]} == 0)); then
  echo "disks ok: the configuration finds all of them"
fi
exit "$problems"
