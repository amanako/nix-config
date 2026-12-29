usage() {
  cat <<'USAGE'
Usage: persist-migrate [<host>] [--target-host <hostname>] [--dry-run] [--user USER] [--stop-service UNIT]... [--relabel] [--no-bootstrap]

Copy every path declared under environment.persistence or home.persistence
into its persistent-storage destination. Missing destinations are created
with the ownership/mode from the evaluated config. Nothing is deleted;
copying is the default.

First, it checks that the new configuration finds its disks, and changes nothing
if not. Partitions it finds by a label they don't have yet can be named with
--relabel.

Then the subvolumes the host's btrfs mounts need are created, if missing, and
filled with what the running system has there, such as all of /home. The root
subvolume starts empty. The old files are kept: in the old root, or as
<name>.persist-migrate-old next to the subvolume. /nix is not copied, as
installing the system recreates it. The subvolume holding the persistent storage
is also mounted, and stays so.

The host defaults to the current one, except with --target-host.

Options:
  --target-host        machine reachable over SSH to run the script for
  --dry-run            Only print what would be created/copied.
  --user USER          Restrict Home Manager persistence to USER (comma-separated).
  --stop-service UNIT  Stop UNIT before copying; repeatable.
  --relabel            Give partitions the labels the configuration finds them by.
  --no-bootstrap       Do not create or mount btrfs subvolumes.
  -h, --help           Show this help.

Local copies need root. With --target-host, all mutations run on the
remote host (connect as root or a user with passwordless sudo).

USAGE
}

host=""
ssh_dest=""
rsync_dest=""
dry=0
only_users=""
stop_services=()
unfilled_nix=0
bootstrap=1
relabel=0

while (($#)); do
  case "$1" in
    --dry-run)
      dry=1
      ;;
    --target-host)
      shift
      [[ $# -gt 0 ]] || {
        echo "persist-migrate: --target-host needs a value" >&2
        exit 1
      }
      ssh_dest="$1"
      rsync_dest="$1:"
      ;;
    --user)
      shift
      [[ $# -gt 0 ]] || {
        echo "persist-migrate: --user needs a value" >&2
        exit 1
      }
      only_users="$1"
      ;;
    --stop-service)
      shift
      [[ $# -gt 0 ]] || {
        echo "persist-migrate: --stop-service needs a unit" >&2
        exit 1
      }
      stop_services+=("$1")
      ;;
    --relabel)
      relabel=1
      ;;
    --no-bootstrap)
      bootstrap=0
      ;;
    -h | --help)
      usage
      exit 0
      ;;

    -*)
      echo "persist-migrate: unknown option: $1 (see --help)" >&2
      exit 1
      ;;
    *)
      [[ -z "$host" ]] || {
        echo "persist-migrate: unexpected argument: $1" >&2
        exit 1
      }
      host="$1"
      ;;
  esac
  shift
done

if [[ -z "$host" && -n "$ssh_dest" ]]; then
  echo "persist-migrate: name the host whose configuration to use for $ssh_dest" >&2
  exit 1
fi
host="${host:-$(uname -n)}"
if [[ -z "$ssh_dest" && "$host" != "$(uname -n)" ]]; then
  echo "persist-migrate: comparing this machine, $(uname -n), with the configuration of $host" >&2
fi

# Local copies need root. In remote mode all mutations happen via ssh,
# so no local privilege is required.
if [[ -z "$ssh_dest" ]] && ((EUID != 0 && dry == 0)); then
  echo "persist-migrate: run as root for local copies (use --dry-run to preview)" >&2
  exit 1
fi

if ((dry == 1)); then
  printf 'persist-migrate: evaluating persistence config for %s (dry-run)...\n' "$host" >&2
else
  target="this host"
  [[ -z "$ssh_dest" ]] || target="$ssh_dest"
  printf 'persist-migrate: evaluating persistence config for %s; mutations target %s\n' "$host" "$target" >&2
fi

ssh_run() {
  # Usage: ssh_run <script>
  # Use a non-login shell with an explicit PATH so remote profiles
  # cannot inject terminal-control sequences into our output.
  local script="$1"
  local full="export PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin; $script"
  ssh -o BatchMode=yes "$ssh_dest" "bash -c $(printf '%q' "$full")" </dev/null
}

# Copy src to dst in the same namespace as the mutations: on the
# remote host (plain paths) when --target-host is set, locally
# otherwise.
run_rsync() {
  local src="$1" dst="$2" is_dir="$3"
  local -a opts=(-aAX --numeric-ids --info=NAME --stats)
  local src_arg="$src" dst_arg="$dst"
  if [[ "$is_dir" == "1" ]]; then
    src_arg="$src/"
    dst_arg="$dst/"
  fi

  if [[ -z "$ssh_dest" ]]; then
    rsync "${opts[@]}" "$src_arg" "$dst_arg"
    return $?
  fi

  # shellcheck disable=SC2155
  local cmd="export PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin; rsync $(printf '%q ' "${opts[@]}") $(printf '%q' "$src_arg") $(printf '%q' "$dst_arg")"
  # shellcheck disable=SC2089
  ssh -o BatchMode=yes "$ssh_dest" "bash -c $(printf '%q' "$cmd")" </dev/null
}

# Project only scalar fields. The full persistence submodules contain
# assertions/derivations that `nix eval --json` cannot serialize.
project=$(cat <<'NIX'
p: let
  enabled = builtins.filter (r: r.enable or true) (builtins.attrValues p);
  dirsOf = r:
    (r.directories or [])
    ++ builtins.concatMap (u: u.directories or []) (builtins.attrValues (r.users or {}));
  filesOf = r:
    (r.files or [])
    ++ builtins.concatMap (u: u.files or []) (builtins.attrValues (r.users or {}));
  allDirs = builtins.concatMap dirsOf enabled;
  allFiles = builtins.concatMap filesOf enabled;
  mkDir = d: {
    copy = true;
    root = d.persistentStoragePath;
    src = d.dirPath;
    dst = d.persistentStoragePath + d.dirPath;
    user = d.user;
    group = d.group or null;
    mode = d.mode;
    defUser = d.defaultPerms.user;
    defGroup = d.defaultPerms.group or null;
    defMode = d.defaultPerms.mode;
  };
  mkFile = f: {
    copy = true;
    root = f.persistentStoragePath;
    src = f.filePath;
    dst = f.persistentStoragePath + f.filePath;
    # Some persistence file entries expose only file paths; fall
    # back to directory defaults when ownership/mode are absent.
    user = (f.user or null);
    group = (f.group or null);
    mode = (f.mode or "0644");
    # For file entries the schema does not always expose defaultPerms.
    # For directory ancestor creation we just fall back to the file's
    # own perms.
    defUser = (f.defaultPerms.user or f.user or null);
    defGroup = (f.defaultPerms.group or f.group or null);
    # Some persistence file entries expose ownership but not a
    # numeric mode. In that case, mirror directories' typical
    # default (0755) for ancestor creation.
    defMode = (f.defaultPerms.mode or f.mode or "0755");
  };
in {
  roots = builtins.map (r: r.persistentStoragePath) enabled;
  dirs =
    builtins.map mkDir allDirs
    ++ builtins.map (f: (mkDir f.parentDirectory) // {copy = false;}) allFiles;
  files = builtins.map mkFile allFiles;
}
NIX
)

eval_persistence() {
  local attr="$1"
  nix --accept-flake-config eval --json "$FLAKE#$attr" --apply "$project"
}

if [[ -n "$only_users" ]]; then
  IFS=',' read -r -a users <<<"$only_users"
else
  users_attr="nixosConfigurations.$host.config.home-manager.users"
  user_names=$(
    nix --accept-flake-config eval --json "$FLAKE#$users_attr" \
      --apply 'x: builtins.attrNames x'
  )
  mapfile -t users < <(printf '%s' "$user_names" | jq -r '.[]')
fi

# Merge host-level persistence with every relevant user scope. Both
# `environment.persistence.*.users.<user>` and
# `home-manager.users.<user>.home.persistence` are covered.
host_attr="nixosConfigurations.$host.config.environment.persistence"
combined=$(
  {
    printf '%s\n' "$(eval_persistence "$host_attr")"
    if ((${#users[@]} > 0)); then
      for user in "${users[@]}"; do
        user_attr="nixosConfigurations.$host.config.home-manager.users.$user.home.persistence"
        eval_persistence "$user_attr"
      done
    fi
  } | jq -s '{
    roots: (map(.roots[]) | unique),
    dirs: (
      map(.dirs[])
      | group_by(.dst)
      | map((map(select(.copy == true))[0] // map(select(.copy == false))[0]))
    ),
    files: (map(.files[]) | unique_by(.dst))
  }'
)

dirs_count=$(printf '%s' "$combined" | jq '.dirs | length')
files_count=$(printf '%s' "$combined" | jq '.files | length')

if ((dirs_count + files_count == 0)); then
  echo "persist-migrate: no persistence entries found for $host" >&2
  exit 1
fi

# Runs a helper script on the machine being migrated. On stdin, so that it also
# runs where its store path doesn't exist.
run_helper() {
  local script=$1
  shift
  if [[ -n "$ssh_dest" ]]; then
    ssh -o BatchMode=yes "$ssh_dest" "bash -s -- $(printf '%q ' "$@")" <"$script"
  else
    bash -s -- "$@" <"$script"
  fi
}

# The disks of the new configuration: `<mount point>|<device>|<fs type>|<subvolume>`.
# Encrypted devices have the mount point `-`.
disks=$(
  nix --accept-flake-config eval --json "$FLAKE#nixosConfigurations.$host.config" --apply 'c: let
    subvolOf = m: let
      subvols = builtins.filter (o: builtins.substring 0 7 o == "subvol=") m.options;
    in
      if subvols == [] then "" else builtins.substring 7 (-1) (builtins.head subvols);
  in
    builtins.map (m: [m.mountPoint m.device m.fsType (subvolOf m)]) (builtins.attrValues c.fileSystems)
    ++ builtins.map (d: ["-" d.device "luks" ""]) (builtins.attrValues c.boot.initrd.luks.devices)' |
    jq -r '.[] | map(. // "") | join("|")'
)

# Before changing anything: whether the new configuration finds its disks here.
# Partitions about to be named are used by their current device meanwhile.
declare -A device_of=()
check_disks() {
  local mapping status=0 line
  local -a entries=()
  mapfile -t entries <<<"$disks"
  mapping=$(run_helper "$CHECK_DISKS" "$relabel" "$dry" "${entries[@]}") || status=$?
  while IFS= read -r line; do
    if [[ "$line" == /dev/*'|'* ]]; then
      device_of[${line%%|*}]=${line#*|}
    elif [[ -n "$line" ]]; then
      echo "$line"
    fi
  done <<<"$mapping"

  ((status != 0)) || return 0
  if ((dry == 1)); then
    echo "persist-migrate: the disks need the changes above before a migration" >&2
  else
    echo "persist-migrate: the disks need the changes above, so nothing was changed" >&2
    exit 1
  fi
}
check_disks

if ((dry == 0 && ${#stop_services[@]} > 0)); then
  printf 'Stopping services: %s\n' "${stop_services[*]}" >&2
  if [[ -n "$ssh_dest" ]]; then
    ssh_run "systemctl stop $(printf '%q ' "${stop_services[@]}")"
  else
    systemctl stop "${stop_services[@]}"
  fi
fi

# Create the btrfs subvolumes the host mounts, and mount those the persisted
# files are copied to. Hosts without btrfs have none.
ensure_subvolumes() {
  if [[ -z "$ssh_dest" ]] && ((EUID != 0)); then
    echo "persist-migrate: checking btrfs subvolumes needs root, skipped" >&2
    return 0
  fi

  local mounts mount_point device fs_type subvol root longest status
  local -A holds_root=()
  mounts=$(
    while IFS='|' read -r mount_point device fs_type subvol; do
      if [[ "$fs_type" == btrfs && -n "$subvol" ]]; then
        echo "$mount_point|${device_of[$device]:-$device}|$subvol"
      fi
    done <<<"$disks"
  )

  # A persistence root is on the subvolume with the longest matching path.
  while IFS= read -r root; do
    longest=""
    while IFS='|' read -r mount_point _; do
      if [[ -n "$mount_point" && "$root/" == "$mount_point"/* ]] && ((${#mount_point} > ${#longest})); then
        longest="$mount_point"
      fi
    done <<<"$mounts"
    [[ -z "$longest" ]] || holds_root[$longest]=1
  done < <(jq -r '.roots[]' <<<"$combined")

  while IFS='|' read -r mount_point device subvol; do
    [[ -n "$mount_point" ]] || continue
    status=0
    run_helper "$CREATE_SUBVOLUME" "$device" "$subvol" "$mount_point" "${holds_root[$mount_point]:-0}" "$dry" || status=$?
    case $status in
      0) ;;
      3) unfilled_nix=1 ;;
      *) exit "$status" ;;
    esac
  done <<<"$mounts"
}

if ((bootstrap == 1)); then
  ensure_subvolumes
fi

same_inode_local() {
  [[ -e "$1" || -L "$1" ]] && [[ -e "$2" || -L "$2" ]] || return 1
  local a b
  a=$(stat -c '%d:%i' -- "$1" 2>/dev/null) || return 1
  b=$(stat -c '%d:%i' -- "$2" 2>/dev/null) || return 1
  [[ "$a" == "$b" ]]
}

# Filesystem predicates must run in the same namespace as the
# mutations. In remote mode we stat every relevant path in ONE ssh
# call up front and cache the results, avoiding dozens of round-trips.
declare -A path_exists_cache=() path_isdir_cache=() path_inode_cache=()

if [[ -n "$ssh_dest" ]]; then
  check_paths=$(
    printf '%s' "$combined" | jq -r '
      # With all parent directories, which ensure_dir asks about.
      def with_parents: split("/") as $parts | range(2; ($parts | length) + 1) | $parts[:.] | join("/");
      [(.roots[], (.dirs[] | .src, .dst), (.files[] | .src, .dst)) | with_parents]
      | unique
      | .[]
    '
  )
  # shellcheck disable=SC2016
  remote_stat='
    export PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin
    while IFS= read -r p; do
      [[ -e "$p" || -L "$p" ]] && e=1 || e=0
      [[ -d "$p" ]] && d=1 || d=0
      i=$(stat -c "%d:%i" -- "$p" 2>/dev/null || true)
      printf "%s\t%s\t%s\t%s\n" "$p" "$e" "$d" "$i"
    done
  '
  while IFS=$'\t' read -r p e d i; do
    [[ -n "$p" ]] || continue
    path_exists_cache[$p]="$e"
    path_isdir_cache[$p]="$d"
    path_inode_cache[$p]="$i"
  done < <(
    printf '%s\n' "$check_paths" | ssh -o BatchMode=yes "$ssh_dest" "bash -c $(printf '%q' "$remote_stat")"
  )
fi

path_exists() {
  local path="$1"
  if [[ -z "$ssh_dest" ]]; then
    [[ -e "$path" || -L "$path" ]]
    return $?
  fi
  [[ ${path_exists_cache[$path]:-0} == 1 ]]
}

path_is_dir() {
  local path="$1"
  if [[ -z "$ssh_dest" ]]; then
    [[ -d "$path" ]]
    return $?
  fi
  [[ ${path_isdir_cache[$path]:-0} == 1 ]]
}

same_inode() {
  local src="$1" dst="$2"
  if [[ -z "$ssh_dest" ]]; then
    same_inode_local "$src" "$dst"
    return $?
  fi
  local a b
  a=${path_inode_cache[$src]:-}
  b=${path_inode_cache[$dst]:-}
  [[ -n "$a" && -n "$b" && "$a" == "$b" ]]
}

# Create a destination and its missing ancestors. Existing directories are left as
# they are. New ones get the owner and mode of the directory they stand for in the
# running system. If there is none, the leaf gets its entry's own permissions, and
# ancestors its defaultPerms.
declare -A seen_dir_msgs=()

ensure_dir() {
  local dest="$1" root="$2" user="$3" group="$4" mode="$5"
  local defUser="$6" defGroup="$7" defMode="$8"
  dest=$(realpath -m "$dest")
  root=$(realpath -m "$root")
  local rel="${dest#"$root"}"
  local -a parts=()
  IFS='/' read -r -a parts <<<"$rel"

  local cur="$root" live="" part owner og pm perms

  # Batched, so that remote mode needs only one ssh call.
  local -a ops=()

  for part in "${parts[@]}"; do
    [[ -n "$part" ]] || continue
    cur="$cur/$part"
    live="$live/$part"
    if path_is_dir "$cur"; then continue; fi
    owner="$defUser"
    og="$defGroup"
    pm="$defMode"

    if [[ "$cur" == "$dest" ]]; then
      owner="$user"
      og="$group"
      pm="$mode"
    elif [[ "$cur" == "$root/home/$owner" ]]; then
      pm="0700"
    fi

    [[ -n "$owner" ]] || owner="$user"
    [[ -n "$owner" ]] || owner="root"

    [[ -n "$og" ]] || og="$(id -gn "$owner" 2>/dev/null || echo root)"
    [[ -n "$pm" ]] || pm="0755"

    if path_is_dir "$live"; then
      perms="like $live"
    else
      perms="$owner:$og $pm"
    fi

    if ((dry == 1)); then
      if [[ -z ${seen_dir_msgs[$cur]+x} ]]; then
        seen_dir_msgs[$cur]=1
        printf 'would create dir %s%s (%s)\n' "$rsync_dest" "$cur" "$perms"
      fi
      continue
    fi

    # An earlier entry may have created it since the paths were looked up. Private
    # until it has its final permissions.
    ops+=("if [ ! -d $(printf '%q' "$cur") ]; then")
    ops+=("mkdir -m 0700 -- $(printf '%q' "$cur")")
    if [[ "$perms" == like\ * ]]; then
      ops+=("chown --reference=$(printf '%q %q' "$live" "$cur")")
      ops+=("chmod --reference=$(printf '%q %q' "$live" "$cur")")
    else
      ops+=("chown -- $(printf '%q %q' "$owner:$og" "$cur")")
      ops+=("chmod -- $(printf '%q %q' "$pm" "$cur")")
    fi
    ops+=("fi")
  done

  ((${#ops[@]} > 0)) || return 0
  if [[ -n "$ssh_dest" ]]; then
    ssh_run "$(printf '%s\n' "set -e" "${ops[@]}")"
  else
    bash -c "$(printf '%s\n' "set -e" "${ops[@]}")"
  fi
}

copy_dir() {
  local shouldCopy="$1" src="$2" dst="$3" root="$4" user="$5"
  local group="$6" mode="$7" defUser="$8" defGroup="$9" defMode="${10}"
  src=$(realpath -m "$src")
  dst=$(realpath -m "$dst")
  root=$(realpath -m "$root")

  if same_inode "$src" "$dst"; then
    printf 'skip (already persistent): %s\n' "$src"
    return 0
  fi

  ensure_dir "$dst" "$root" "$user" "$group" "$mode" "$defUser" "$defGroup" "$defMode"

  # File parent dirs are created above; don't rsync their contents.
  # jq emits the boolean as "true"/"false" via `tostring`.
  if [[ "$shouldCopy" != "true" ]]; then
    return 0
  fi

  if ! path_exists "$src"; then
    printf 'skip (source missing): %s\n' "$src"
    return 0
  fi

  if ((dry == 1)); then
    printf 'would rsync dir %s%s -> %s%s\n' "$rsync_dest" "$src" "$rsync_dest" "$dst"
    return 0
  fi

  printf 'rsync dir %s%s -> %s%s\n' "$rsync_dest" "$src" "$rsync_dest" "$dst"
  run_rsync "$src" "$dst" 1
}

copy_file() {
  local src="$1" dst="$2" root="$3" user="$4" group="$5" mode="$6" defUser="$7" defGroup="$8" defMode="$9"
  src=$(realpath -m "$src")
  dst=$(realpath -m "$dst")
  root=$(realpath -m "$root")

  if same_inode "$src" "$dst"; then
    printf 'skip (already persistent): %s\n' "$src"
    return 0
  fi

  if path_is_dir "$dst"; then
    echo "persist-migrate: refusing to replace directory with file: $dst" >&2
    return 1
  fi

  # Only create the file's parent directories; the file itself is
  # created by rsync. Ancestors use the entry's defaultPerms.
  ensure_dir "$(dirname "$dst")" "$root" "$defUser" "$defGroup" "$defMode" "$defUser" "$defGroup" "$defMode"

  if ! path_exists "$src"; then
    printf 'skip (source missing): %s\n' "$src"
    return 0
  fi

  if ((dry == 1)); then
    printf 'would rsync file %s%s -> %s%s\n' "$rsync_dest" "$src" "$rsync_dest" "$dst"
    return 0
  fi

  printf 'rsync file %s%s -> %s%s\n' "$rsync_dest" "$src" "$rsync_dest" "$dst"
  run_rsync "$src" "$dst" 0
}

while IFS= read -r root; do
  [[ -n "$root" ]] || continue
  root=$(realpath -m "$root")
  if ! path_is_dir "$root"; then
    if ((dry == 1)); then
      printf 'would create persistence root %s%s\n' "$rsync_dest" "$root"
    else
      if [[ -n "$ssh_dest" ]]; then
        ssh_run "mkdir -p -- $(printf '%q' "$root") && chown -- root:root $(printf '%q' "$root") && chmod -- 0755 $(printf '%q' "$root")"
      else
        mkdir -p -- "$root"
        chown -- root:root "$root"
        chmod -- 0755 "$root"
      fi
    fi
  fi
done < <(jq -r '.roots[]' <<< "$combined")

while IFS='|' read -r copy src dst root user group mode defUser defGroup defMode; do
  [[ -n "$src" ]] || continue
  copy_dir "$copy" "$src" "$dst" "$root" "$user" "$group" "$mode" "$defUser" "$defGroup" "$defMode"
done < <(
  printf '%s' "$combined" | jq -r '
    .dirs[]
    | [
        (.copy | tostring), .src, .dst, .root, .user,
        (.group // ""), (.mode // "0755"),
        (.defUser // .user), (.defGroup // ""), (.defMode // "0755")
      ]
    | join("|")
  '
)

while IFS='|' read -r src dst root user group mode defUser defGroup defMode; do
  [[ -n "$src" ]] || continue
  copy_file "$src" "$dst" "$root" "$user" "$group" "$mode" "$defUser" "$defGroup" "$defMode"
done < <(
  printf '%s' "$combined" | jq -r '.files[] | [.src, .dst, .root, .user, (.group // ""), (.mode // "0755"), (.defUser // .user), (.defGroup // ""), (.defMode // "0755")] | join("|")'
)

label="copy"
if ((dry == 1)); then
  label="dry-run"
fi
printf 'finished (%s): %s directory entries, %s files\n' "$label" "$dirs_count" "$files_count"

if ((unfilled_nix == 1)); then
  cat >&2 <<'NOTE'

Don't reboot into the new configuration yet: its /nix subvolume has no system, so
it wouldn't boot. Fill it from a live USB with `nixos-install`, see "Migrating
existing state" in docs/impermanence.md.
NOTE
fi
