#!/usr/bin/env bash
#
# Create a user's account on the Anki sync server they chose: generate a password
# and write it, encrypted, where the server and the user's Anki look for it.
# The locations come from the settings, so overriding them is fine. The
# aspects must be included first (see
# modules/den/aspects/sys/anki-sync-server/anki-sync-server.md).
#
# Usage: anki-sync-secret.sh USER@HOST
set -euo pipefail

die() {
  echo "anki-sync-secret: $*" >&2
  exit 1
}

[[ $# -eq 1 && $1 == *@* ]] || die "usage: just anki-sync-secret <user>@<host>"

# Run once more with the tools it needs, rather than fetching them per call.
if [[ -z ${ANKI_SYNC_SECRET_TOOLS:-} ]]; then
  export ANKI_SYNC_SECRET_TOOLS=1
  exec nix shell nixpkgs#sops nixpkgs#jq -c "$BASH" "$0" "$@"
fi

user=${1%@*} host=${1#*@}
for name in "$user" "$host"; do
  # They end up in a Nix expression.
  [[ $name =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ ]] || die "not a user or host name: $name"
done

cd "$(git rev-parse --show-toplevel)"

# Where the settings say both secrets are. Reads no secret and needs none to
# exist. `key` is null when the secret is stored under its own name.
locations=$(nix --accept-flake-config eval --json .#den.hosts --apply "
  hosts: let
    all = builtins.foldl' (a: b: a // b) {} (builtins.attrValues hosts);
    host = name: all.\${name} or (throw \"no host \${name}\");
    user = (host \"$host\").users.\"$user\" or (throw \"no user $user on $host\");
    sync = user.settings.utilities.anki.fleet-sync
      or (throw \"$user on $host doesn't include utilities.anki.fleet-sync\");
    syncKey = sync.syncKey
      or (throw \"$user on $host doesn't include security.sops, so it takes a syncKeyFile instead\");
    server = (host sync.server).settings.sys.anki-sync-server
      or (throw \"\${sync.server} doesn't include sys.anki-sync-server\");
    path = file: builtins.unsafeDiscardStringContext (toString file);
  in {
    username = user.userName;
    inherit (sync) server;
    userFile = path syncKey.sopsFile;
    inherit (syncKey) key format;
    serverFile = path (server.passwordsDir
      or (throw \"\${sync.server} doesn't include security.sops, so it takes passwordFiles instead\"))
      + \"/\${user.userName}.yaml\";
  }
")
get() { jq -r --arg name "$1" '.[$name] // empty' <<<"$locations"; }

username=$(get username)
server=$(get server)
case $(get format) in
  "" | yaml | json) ;;
  *) die "the sync key's format must be yaml or json" ;;
esac

# The settings hold store paths; map them back to this checkout.
source=$(nix --accept-flake-config flake metadata --json . | jq -r .path)
in_repo() {
  [[ $1 == "$source"/* ]] || die "$1 is outside this repository, so create that secret yourself"
  echo "${1#"$source"/}"
}
user_file=$(in_repo "$(get userFile)")
server_file=$(in_repo "$(get serverFile)")

# Key paths as JSON arrays: `a/b` is nested. The user's file also gets the
# password, next to the key, for logging in on other devices.
key=$(get key)
key=${key:-anki-fleet-sync-key}
key_path=$(jq -cn --arg key "$key" '$key | split("/")')
password_path=$(jq -cn --argjson key "$key_path" '
  $key[:-1] + [if $key[-1] == "anki-fleet-sync-key" then "anki-fleet-sync-password" else "password" end]')
[[ $key_path != "$password_path" ]] || die "the sync key can't be stored as \`$key\`: that name is for the password"

[[ ! -e $server_file ]] || die "$server_file already exists; to replace the password, delete it and the user's copy first"

# Look before writing anything. Reading an existing file takes a private key.
if [[ -e $user_file ]]; then
  existing=$(sops decrypt --output-type json "$user_file") || die "can't decrypt $user_file, which already exists"
  for path in "$key_path" "$password_path"; do
    jq -e --argjson path "$path" 'getpath($path) == null' <<<"$existing" >/dev/null ||
      die "$user_file already has ${path}; to replace the password, remove it and $server_file first"
  done
  unset existing
fi

# Only letters and digits, so it can be typed on a phone.
password=$(head -c 512 /dev/urandom | LC_ALL=C tr -dc 'a-zA-Z0-9' | cut -c1-32)
[[ ${#password} -eq 32 ]] || die "couldn't generate a password"
# How Anki's server derives the key: SHA-1 of `user:password`, without a newline.
sync_key=$(printf '%s:%s' "$username" "$password" | sha1sum | cut -d' ' -f1)

# Secrets travel through stdin and exported variables, never as arguments,
# which other users can see. JSON holds what sops encrypts.
export password sync_key

# Encrypts stdin as a new file at $1, to $2 until everything has succeeded.
encrypt() {
  local type=yaml
  [[ $1 != *.json ]] || type=json
  sops encrypt --filename-override "$1" --input-type json --output-type "$type" >"$2"
}

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

jq -n '{password: env.password}' | encrypt "$server_file" "$tmp/server"
if [[ -e $user_file ]]; then
  cp "$user_file" "$tmp/user.${user_file##*.}"
  index() { jq -r 'map("[" + tojson + "]") | join("")' <<<"$1"; }
  jq -n 'env.sync_key' | sops set --value-stdin "$tmp/user.${user_file##*.}" "$(index "$key_path")"
  jq -n 'env.password' | sops set --value-stdin "$tmp/user.${user_file##*.}" "$(index "$password_path")"
  mv "$tmp/user.${user_file##*.}" "$tmp/user"
else
  jq -n --argjson key "$key_path" --argjson password "$password_path" \
    '{} | setpath($key; env.sync_key) | setpath($password; env.password)' |
    encrypt "$user_file" "$tmp/user"
fi

mkdir -p "$(dirname "$server_file")" "$(dirname "$user_file")"
cat "$tmp/server" >"$server_file"
cat "$tmp/user" >"$user_file"
# Nix only sees tracked files.
git add "$server_file" "$user_file"

echo "Wrote $server_file (for $server) and $user_file (for $username)."
echo "Read the password with: nix run nixpkgs#sops -- decrypt $user_file"
