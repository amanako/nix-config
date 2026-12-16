# Shared shell body for the persist-migrate apps. A backend supplies the
# shell fragments `usage`, `decls`, `args` and `preflight`.
{
  name,
  self,
  backend ? {},
}: let
  fragment = key: backend.${key} or "";
in ''
  set -o nounset
  set -o errexit
  set -o pipefail

  usage() {
    cat <<'USAGE'
  Usage: ${name} <host> [--target-host <hostname>] [--dry-run] [--user USER] [--stop-service UNIT]...

  Copy every path declared under environment.persistence or home.persistence
  into its persistent-storage destination. Missing destinations are created
  with the ownership/mode from the evaluated config. Nothing is deleted;
  copying is the default.

  Options:
    --target-host        machine reachable over SSH to run the script for
    --dry-run            Only print what would be created/copied.
    --user USER          Restrict Home Manager persistence to USER (comma-separated).
    --stop-service UNIT  Stop UNIT before copying; repeatable.
    -h, --help           Show this help.

  ${fragment "usage"}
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

  ${fragment "decls"}

  while (($#)); do
    case "$1" in
      --dry-run)
        dry=1
        ;;
      --target-host)
        shift
        [[ $# -gt 0 ]] || {
          echo "${name}: --target-host needs a value" >&2
          exit 1
        }
        ssh_dest="$1"
        rsync_dest="$1:"
        ;;
      --user)
        shift
        [[ $# -gt 0 ]] || {
          echo "${name}: --user needs a value" >&2
          exit 1
        }
        only_users="$1"
        ;;
      --stop-service)
        shift
        [[ $# -gt 0 ]] || {
          echo "${name}: --stop-service needs a unit" >&2
          exit 1
        }
        stop_services+=("$1")
        ;;
      -h | --help)
        usage
        exit 0
        ;;
  ${fragment "args"}
      *)
        [[ -z "$host" ]] || {
          echo "${name}: unexpected argument: $1" >&2
          exit 1
        }
        host="$1"
        ;;
    esac
    shift
  done

  [[ -n "$host" ]] || {
    usage >&2
    exit 1
  }

  # Local copies need root. In remote mode all mutations happen via ssh,
  # so no local privilege is required.
  if [[ -z "$ssh_dest" ]] && ((EUID != 0 && dry == 0)); then
    echo "${name}: run as root for local copies (use --dry-run to preview)" >&2
    exit 1
  fi

  if ((dry == 1)); then
    printf '${name}: evaluating persistence config for %s (dry-run)...\n' "$host" >&2
  else
    target="this host"
    [[ -z "$ssh_dest" ]] || target="$ssh_dest"
    printf '${name}: evaluating persistence config for %s; mutations target %s\n' "$host" "$target" >&2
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
      rsync "''${opts[@]}" "$src_arg" "$dst_arg"
      return $?
    fi

    # shellcheck disable=SC2155
    local cmd="export PATH=/run/current-system/sw/bin:/usr/local/bin:/usr/bin:/bin; rsync $(printf '%q ' "''${opts[@]}") $(printf '%q' "$src_arg") $(printf '%q' "$dst_arg")"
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
    nix --accept-flake-config eval --json "${self}#$attr" --apply "$project"
  }

  if [[ -n "$only_users" ]]; then
    IFS=',' read -r -a users <<<"$only_users"
  else
    users_attr="nixosConfigurations.$host.config.home-manager.users"
    user_names=$(
      nix --accept-flake-config eval --json "${self}#$users_attr" \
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
      if ((''${#users[@]} > 0)); then
        for user in "''${users[@]}"; do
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

  ${fragment "preflight"}

  dirs_count=$(printf '%s' "$combined" | jq '.dirs | length')
  files_count=$(printf '%s' "$combined" | jq '.files | length')

  if ((dirs_count + files_count == 0)); then
    echo "${name}: no persistence entries found for $host" >&2
    exit 1
  fi

  if ((dry == 0 && ''${#stop_services[@]} > 0)); then
    printf 'Stopping services: %s\n' "''${stop_services[*]}" >&2
    if [[ -n "$ssh_dest" ]]; then
      ssh_run "systemctl stop $(printf '%q ' "''${stop_services[@]}")"
    else
      systemctl stop "''${stop_services[@]}"
    fi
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
        [.roots[], (.dirs[] | .src, .dst), (.files[] | .src, .dst)]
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
    [[ ''${path_exists_cache[$path]:-0} == 1 ]]
  }

  path_is_dir() {
    local path="$1"
    if [[ -z "$ssh_dest" ]]; then
      [[ -d "$path" ]]
      return $?
    fi
    [[ ''${path_isdir_cache[$path]:-0} == 1 ]]
  }

  same_inode() {
    local src="$1" dst="$2"
    if [[ -z "$ssh_dest" ]]; then
      same_inode_local "$src" "$dst"
      return $?
    fi
    local a b
    a=''${path_inode_cache[$src]:-}
    b=''${path_inode_cache[$dst]:-}
    [[ -n "$a" && -n "$b" && "$a" == "$b" ]]
  }



  # Create a destination and all its ancestors. Ancestors use the
  # entry's defaultPerms; the leaf uses its own user/group/mode. This
  # mirrors impermanence's own activation-time directory creation.
  declare -A seen_dir_msgs=()

  ensure_dir() {
    local dest="$1" root="$2" user="$3" group="$4" mode="$5"
    local defUser="$6" defGroup="$7" defMode="$8"
    dest=$(realpath -m "$dest")
    root=$(realpath -m "$root")
    local rel="''${dest#"$root"}"
    local -a parts=()
    IFS='/' read -r -a parts <<<"$rel"

    local cur="$root" part owner og pm

    # In remote mode, batch all mutations into one ssh call.
    local -a ops=()

    for part in "''${parts[@]}"; do
      [[ -n "$part" ]] || continue
      cur="$cur/$part"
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

      if ((dry == 1)); then
        if [[ -z ''${seen_dir_msgs[$cur]+x} ]]; then
          seen_dir_msgs[$cur]=1
          printf 'would create dir %s%s (%s:%s %s)\n' "$rsync_dest" "$cur" "$owner" "$og" "$pm"
        fi
        continue
      fi

      if [[ -n "$ssh_dest" ]]; then
        # Quote carefully: use printf '%q' to safely embed paths.
        ops+=("mkdir -p -- $(printf '%q' "$cur")")
        ops+=("chown -- $(printf '%q' "$owner:$og") $(printf '%q' "$cur")")
        ops+=("chmod -- $(printf '%q' "$pm") $(printf '%q' "$cur")")
      else
        mkdir -p -- "$cur"
        chown -- "$owner:$og" "$cur"
        chmod -- "$pm" "$cur"
      fi
    done

    if ((dry == 0)) && [[ -n "$ssh_dest" ]] && ((''${#ops[@]} > 0)); then
      ssh_run "$(printf '%s\n' "''${ops[@]}")"
    fi
  }

  copy_dir() {
    local shouldCopy="$1" src="$2" dst="$3" root="$4" user="$5"
    local group="$6" mode="$7" defUser="$8" defGroup="$9" defMode="''${10}"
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
      echo "${name}: refusing to replace directory with file: $dst" >&2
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
''
