#!/usr/bin/env bash
#
# Create the password a host logs in to its restic server with: write it,
# encrypted, where `sys.restic.client` looks for it, and print its hash for the
# `serverPasswordHash` setting, which may still be missing. The host must include
# `security.sops`. See modules/den/aspects/sys/restic/restic.md.
#
# Usage: restic-secret.sh HOST
set -euo pipefail

die() {
  echo "restic-secret: $*" >&2
  exit 1
}

[[ $# -eq 1 ]] || die "usage: just restic-secret <host>"
host=$1
# It ends up in a Nix expression.
[[ $host =~ ^[A-Za-z0-9_][A-Za-z0-9._-]*$ ]] || die "not a host name: $host"

# Run once more with the tools it needs, rather than fetching them per call.
if [[ -z ${RESTIC_SECRET_TOOLS:-} ]]; then
  export RESTIC_SECRET_TOOLS=1
  exec nix shell nixpkgs#sops nixpkgs#jq nixpkgs#mkpasswd -c "$BASH" "$0" "$@"
fi

cd "$(git rev-parse --show-toplevel)"

# Where the settings say the secret is. Reads no secret and needs none to exist.
location=$(nix --accept-flake-config eval --json .#den.hosts --apply "
  hosts: let
    all = builtins.foldl' (a: b: a // b) {} (builtins.attrValues hosts);
    host = all.\"$host\" or (throw \"no host $host\");
    client = host.settings.sys.restic.client
      or (throw \"$host doesn't include sys.restic.client\");
    secret = client.serverPassword
      or (throw \"$host doesn't include security.sops, so it takes a serverPasswordFile instead\");
  in {
    file = builtins.unsafeDiscardStringContext (toString secret.sopsFile);
    inherit (secret) key format;
  }
")
get() { jq -r --arg name "$1" '.[$name] // empty' <<<"$location"; }

case $(get format) in
  "" | yaml | json) ;;
  *) die "the secret's format must be yaml or json" ;;
esac

# The settings hold store paths; map them back to this checkout.
source=$(nix --accept-flake-config flake metadata --json . | jq -r .path)
file=$(get file)
[[ $file == "$source"/* ]] || die "$file is outside this repository, so create that secret yourself"
file=${file#"$source"/}

key=$(get key)
# `a/b` is nested.
key_path=$(jq -cn --arg key "${key:-restic-server-password}" '$key | split("/")')

# Look before writing anything. Reading an existing file takes a private key.
if [[ -e $file ]]; then
  existing=$(sops decrypt --output-type json "$file") || die "can't decrypt $file, which already exists"
  jq -e --argjson path "$key_path" 'getpath($path) == null' <<<"$existing" >/dev/null ||
    die "$file already has $key_path; to replace the password, remove it first"
  unset existing
fi

password=$(head -c 1024 /dev/urandom | LC_ALL=C tr -dc 'a-zA-Z0-9' | cut -c1-48)
[[ ${#password} -eq 48 ]] || die "couldn't generate a password"
# Passwords travel through stdin and exported variables, never as arguments,
# which other users can see.
hash=$(printf '%s' "$password" | mkpasswd --method=bcrypt --rounds=8 --stdin)
export line="RESTIC_REST_PASSWORD=$password"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

type=yaml
[[ $file != *.json ]] || type=json
if [[ -e $file ]]; then
  cp "$file" "$tmp/new.$type"
  jq -n 'env.line' | sops set --value-stdin "$tmp/new.$type" "$(jq -r 'map("[" + tojson + "]") | join("")' <<<"$key_path")"
else
  jq -n --argjson key "$key_path" '{} | setpath($key; env.line)' |
    sops encrypt --filename-override "$file" --input-type json --output-type "$type" >"$tmp/new.$type"
fi

mkdir -p "$(dirname "$file")"
cat "$tmp/new.$type" >"$file"
# Nix only sees tracked files.
git add "$file"

echo "Wrote $file. Now set, for $host:"
echo
echo "  settings.sys.restic.client.serverPasswordHash = \"$hash\";"
