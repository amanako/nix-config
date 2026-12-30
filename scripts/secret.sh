#!/usr/bin/env bash
#
# Create or edit an encrypted secret, by the name it is declared under or by the
# path of its file. Without arguments, list the ones to create, the existing
# ones, and what is in the encrypted files that no host or user reads, as far as
# your age key can decrypt them. `--all` adds everyone else's. See docs/sops-secrets.md.
#
# Usage: secret.sh [--all]
#        secret.sh NAME [HOST | USER@HOST]
#        secret.sh PATH [SOPS OPTIONS...]
set -euo pipefail
# Stop on failures inside `$(...)` too.
shopt -s inherit_errexit

die() {
  echo "secret: $*" >&2
  exit 1
}

# Run once more with the tools it needs, rather than fetching them per call.
if [[ -z ${SECRET_TOOLS:-} ]]; then
  export SECRET_TOOLS=1
  exec nix shell nixpkgs#sops nixpkgs#jq nixpkgs#yq-go nixpkgs#age -c "$BASH" "$0" "$@"
fi

cd "$(git rev-parse --show-toplevel)"

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Every secret declared on host $1 and for its users, or on all hosts, as a JSON
# array of {entity, name, file, key, format, description, optional}. Reads no
# secret and needs none to exist.
declared() {
  local all logins source
  all=$(nix --accept-flake-config eval --json .#nixosConfigurations --apply "
    configs: let
      only = \"${1:-}\";
      allHosts = builtins.attrNames configs;
      hosts =
        if only == \"\" then allHosts
        else if configs ? \${only} then [only]
        else throw \"no host \`\${only}\`, choose one of: \${builtins.concatStringsSep \", \" allHosts}.\";
      list = entity: secrets:
        map (name: {
          inherit entity name;
          file = builtins.unsafeDiscardStringContext (toString secrets.\${name}.sopsFile);
          inherit (secrets.\${name}) key format description;
          optional = false;
        }) (builtins.attrNames secrets);
    in
      builtins.concatMap (host: let
        inherit (configs.\${host}) config;
        users = config.home-manager.users or {};
      in
        list host (config.sops.secrets or {})
        ++ builtins.concatMap (user: list \"\${user}@\${host}\" (users.\${user}.sops.secrets or {}))
        (builtins.attrNames users))
      hosts
  ")
  # `security.sops.user-passwords` declares a login password only once it is in
  # the host's file, so add those of its other users.
  logins=$(nix --accept-flake-config eval --json .#den --apply "
    den: let
      only = \"${1:-}\";
      hosts = builtins.foldl' (a: b: a // b) {} (builtins.attrValues den.hosts);
    in
      builtins.concatMap (name: let
        host = hosts.\${name};
      in
        if (only == \"\" || only == name) && host.hasAspect den.aspects.security.sops.user-passwords
        then
          map (user: {
            entity = name;
            name = \"\${user.userName}-hashed-password\";
            file = builtins.unsafeDiscardStringContext (toString host.settings.security.sops.secretsDir) + \"/user-passwords.yaml\";
            key = user.userName;
            format = \"yaml\";
            description = \"Login password of \${user.userName}, hashed with mkpasswd.\";
            optional = true;
          }) (builtins.attrValues host.users)
        else [])
      (builtins.attrNames hosts)
  ")
  all=$(jq --argjson logins "$logins" '
    . as $all
    | . + ($logins | map(. as $login | select(any($all[]; .entity == $login.entity and .name == $login.name) | not)))
    | sort_by(.entity)
  ' <<<"$all")
  # The settings hold store paths; map them back to this checkout.
  source=$(nix --accept-flake-config flake metadata --json . | jq -r .path)
  jq --arg source "$source/" 'map(.file |= ltrimstr($source))' <<<"$all"
}

# The keys in encrypted file $1, `a/b` for nested ones, as a JSON array. Sops
# leaves them readable.
keys_of() {
  yq -o=json '.' "$1" | jq -c 'del(.sops) | [paths(scalars) | map(tostring) | join("/")]'
}

# Your public keys as a JSON array, from the private keys sops would use, or
# `null` when they can't be told.
own_keys() {
  local file keys="" found
  [[ -z ${SOPS_AGE_KEY_CMD:-} ]] || {
    echo null; return
  }
  if [[ -n ${SOPS_AGE_KEY:-} ]]; then
    found=$(age-keygen -y <<<"$SOPS_AGE_KEY" 2>/dev/null) || {
      echo null; return
    }
    keys+=$found$'\n'
  fi
  for file in "${SOPS_AGE_KEY_FILE:-}" "${XDG_CONFIG_HOME:-$HOME/.config}/sops/age/keys.txt"; do
    [[ -n $file && -r $file ]] || continue
    found=$(age-keygen -y "$file" 2>/dev/null) || {
      echo null; return
    }
    keys+=$found$'\n'
  done
  jq -Rn '[inputs | select(. != "")] | unique | if . == [] then null else . end' <<<"$keys"
}

# Who a public key belongs to, as .sops.yaml notes next to it.
owners() {
  local key owner
  while IFS= read -r key; do
    owner=$(grep -F -m1 -- "- $key" .sops.yaml | sed -n 's/.*# //p') || true
    echo "${owner:-$key}"
  done | paste -sd, | sed 's/,/, /g'
}

# What each existing file holds: {<file>: {keys, recipients}}, for the files secrets $1 come
# from and the remaining arguments. `keys` is null when the file is one secret.
contents() {
  local secrets=$1 file keys
  shift
  {
    jq -r '.[].file' <<<"$secrets"
    printf '%s\n' "$@"
  } | sort -u | while IFS= read -r file; do
    [[ -f $file ]] || continue
    keys=null
    if [[ $file =~ \.(yaml|json)$ ]] &&
      ! jq -e --arg file "$file" 'any(.[]; .file == $file and .format != "yaml" and .format != "json")' <<<"$secrets" >/dev/null; then
      keys=$(keys_of "$file")
    fi
    # Sops leaves its own part readable, also around a binary secret.
    yq -p=yaml -o=json '.sops' "$file" |
      jq -c --arg file "$file" --argjson keys "$keys" \
        '{key: $file, value: {keys: $keys, recipients: [.. | objects | .recipient // empty]}}'
  done | jq -s 'from_entries'
}

# Add to the secrets $1, given the `contents` $2 and `own_keys` $3: their `state`,
# their `recipients`, whether you are one of them (`mine`), and the commands
# to `create` and `edit` them. Some have a recipe generating them in the right
# format.
annotate() {
  local rules
  rules=$(yq -o=json '.creation_rules' .sops.yaml)
  jq --argjson files "$2" --argjson own "$3" --argjson rules "$rules" --arg here "$(uname -n)" '
    . as $all
    | map(
        . as {$entity, $name, $key}
        | $files[.file] as $content
        | .state = (
            if $content == null then "missing file"
            elif $content.keys == null or $key == "" then "present"
            elif any($content.keys[]; . == $key or startswith($key + "/")) then "present"
            else "missing key" end)
        # A new file gets those of the first rule matching its path.
        | .recipients = ($content.recipients
            // (.file as $file | first($rules[] | select(.path_regex as $regex | $file | test($regex)) | [.key_groups[].age[]?]))
            // [])
        | .mine = ($own == null or any(.recipients[]; IN($own[])))
        | .generated = (
            if $name == "restic-server-password" then "just restic-secret \($entity)"
            elif $name == "anki-fleet-sync-key" then "just anki-sync-secret \($entity)"
            elif $name | startswith("anki-sync-") then
              ($name | ltrimstr("anki-sync-")) as $user
              | first($all[] | select(.name == "anki-fleet-sync-key" and (.entity | startswith($user + "@"))) | .entity)
                // "\($user)@<host>"
              | "just anki-sync-secret \(.)"
            else null end)
        # The host or user only where the name alone means another secret, or
        # several (see `by_name`).
        | [$all[] | select(.name == $name)] as $same
        | ([$same[] | select(.entity == $here or (.entity | endswith("@" + $here)))] | if . == [] then $same else . end) as $meant
        | "just secret \($name)" as $short
        | .edit = (if ($meant | unique_by([.file, .key]) | length) == 1 and any($meant[]; .entity == $entity)
            then $short else "\($short) \($entity)" end)
        | .create = (.generated // .edit)
      )' <<<"$1"
}

# Print the rows on stdin (tab-separated) as a table under heading $1, with the
# remaining arguments as column names. A line separates the hosts and users of a
# `FOR` column. Nothing when there are no rows.
table() {
  local heading=$1 rows
  shift
  rows=$(cat)
  [[ -n $rows ]] || return 0
  printf '%s\n' "$heading"
  {
    (
      IFS=$'\t'
      printf '%s\n' "$*"
    )
    printf '%s\n' "$rows"
  } | awk -F '\t' '
    { for (i = 1; i <= NF; i++) { cell[NR, i] = $i; if (length($i) > width[i]) width[i] = length($i) } }
    function line(left, middle, right,    i, j) {
      printf "%s", left
      for (i = 1; i <= NF; i++) {
        for (j = 0; j < width[i] + 2; j++) printf "─"
        printf "%s", i < NF ? middle : right "\n"
      }
    }
    END {
      line("┌", "┬", "┐")
      for (row = 1; row <= NR; row++) {
        if (row == 2 || row > 2 && cell[1, 1] == "FOR" && cell[row, 1] != cell[row - 1, 1]) line("├", "┼", "┤")
        for (i = 1; i <= NF; i++) printf "│ %-" width[i] "s ", cell[row, i]
        print "│"
      }
      line("└", "┴", "┘")
    }'
  echo
}

# $1: `--all` to include secrets you can't decrypt.
list() {
  local secrets files tracked own hidden
  secrets=$(declared)
  mapfile -t tracked < <(git ls-files 'assets/hosts/*/secrets/*' 'assets/users/*/secrets/*')
  files=$(contents "$secrets" "${tracked[@]}")
  own=$(own_keys)
  secrets=$(annotate "$secrets" "$files" "$own")
  [[ $own != null ]] || printf "Can't tell what your age key decrypts (is there one?), so this lists every secret.\n\n"

  jq -r '.[] | select(.mine and .state != "present" and (.optional | not))
    | [.entity, .name, .state, .create] | @tsv' <<<"$secrets" |
    table "To create" FOR SECRET STATE "CREATE WITH"

  jq -r '.[] | select(.mine and .state != "present" and .optional)
    | [.entity, .name, .state, .create] | @tsv' <<<"$secrets" |
    table "Optional: login passwords (hashed, from \`mkpasswd\`)" FOR SECRET STATE "CREATE WITH"

  jq -r '.[] | select(.mine and .state == "present")
    | [.entity, .name, .edit] | @tsv' <<<"$secrets" |
    table "Present" FOR SECRET "EDIT WITH"

  hidden=$(jq 'map(select(.mine | not)) | length' <<<"$secrets")
  if [[ ${1:-} == --all ]]; then
    jq -r '.[] | select(.mine | not)
      | [.entity, .name, .state + (if .optional and .state != "present" then " (optional)" else "" end)] | @tsv' <<<"$secrets" |
      table "Other people's, which your key can't decrypt" FOR SECRET STATE
  fi

  jq -r --argjson secrets "$secrets" --argjson own "$own" --arg all "${1:-}" '
    to_entries[]
    | select($own == null or $all == "--all" or any(.value.recipients[]; IN($own[])))
    | .key as $file
    | [$secrets[] | select(.file == $file) | .key] as $read
    | if $read == [] then [$file, "(all)"]
      elif .value.keys == null or any($read[]; . == "") then empty
      else .value.keys[]
        | . as $key
        | select(any($read[]; . as $r | $key == $r or ($key | startswith($r + "/"))) | not)
        | [$file, $key]
      end
    | @tsv' <<<"$files" |
    table "Encrypted, but read by no host or user" FILE KEY

  if [[ $hidden -gt 0 && ${1:-} != --all ]]; then
    echo "$hidden more can't be decrypted with your key: just secret --all"
  fi
}

# Edit $1 with sops, passing it the remaining arguments.
edit() {
  local file=$1
  shift
  mkdir -p "$(dirname "$file")"
  # sops exits with 200 when the file was left unchanged.
  sops edit "$@" "$file" || [[ $? -eq 200 ]]
  # Nix only sees tracked files. Nothing to add if a new file wasn't saved.
  if [[ -e $file ]]; then
    git add "$file"
  else
    rmdir --ignore-fail-on-non-empty "$(dirname "$file")"
  fi
}

# Have sops start `secret-editor.sh`, which describes the secret in the editor
# and has the keys in place. Creating a file with them beforehand would take a
# private key to edit it.
#
# $1: file, $2: format, $3: fields (JSON), $4: description
describe() {
  local editor=${SOPS_EDITOR:-${EDITOR:-}} candidate
  for candidate in vim nano vi; do
    [[ -z $editor ]] || break
    ! command -v "$candidate" >/dev/null || editor=$candidate
  done
  [[ -n $editor ]] || die "no editor found; set EDITOR."
  export SECRET_EDITOR=$editor SECRET_STATE=$tmp SECRET_NEW="" \
    SECRET_FORMAT=$2 SECRET_FIELDS=$3 SECRET_DESCRIPTION=$4
  [[ -e $1 ]] || SECRET_NEW=1
  # Sops splits the variable at spaces, which this checkout's path may have.
  ln -s "$PWD/scripts/secret-editor.sh" "$tmp/editor"
  export SOPS_EDITOR=$tmp/editor
}

by_name() {
  local name=$1 scope=${2:-} secrets matches chosen file key format description fields
  # It ends up in a Nix expression.
  [[ $scope =~ ^([A-Za-z0-9_][A-Za-z0-9._-]*@)?[A-Za-z0-9_][A-Za-z0-9._-]*$ || -z $scope ]] ||
    die "not a host or user@host: \`$scope\`."

  secrets=$(declared "${scope#*@}")

  # Of the scope given, or else of this host if it has any. Users sharing a
  # file on several hosts share the secret.
  matches=$(jq --arg name "$name" --arg scope "$scope" --arg here "$(uname -n)" '
    def on($host): .entity == $host or (.entity | endswith("@" + $host));
    map(select(.name == $name and ($scope == "" or on($scope))))
    | (map(select(on($here))) | select(length > 0)) // .
    | unique_by([.file, .key])' <<<"$secrets")

  case $(jq length <<<"$matches") in
  0) die "no secret named \`$name\` is declared${scope:+ for \`$scope\`}. \`just secret\` lists them. For an aspect not included yet, use the path of its file." ;;
  1) ;;
  *) die "several secrets are named \`$name\`; add one of: $(jq -r 'map(.entity) | join(", ")' <<<"$matches")." ;;
  esac
  chosen=$(annotate "$secrets" "$(contents "$matches")" "$(own_keys)" |
    jq --argjson match "$(jq '.[0]' <<<"$matches")" '.[] | select(.entity == $match.entity and .name == $match.name)')
  file=$(jq -r .file <<<"$chosen")
  key=$(jq -r .key <<<"$chosen")
  format=$(jq -r .format <<<"$chosen")
  description=$(jq -r .description <<<"$chosen")
  [[ $file != /* ]] || die "\`$file\` is outside this repository, so edit that secret yourself."

  # Creating a file takes no key, but reading or changing one does.
  if [[ -e $file && $(jq -r .mine <<<"$chosen") == false ]]; then
    die "your key can't decrypt \`$file\`, only those of: $(jq -r '.recipients[]' <<<"$chosen" | owners)."
  fi

  # Written by hand, these easily end up in the wrong format.
  if [[ $(jq -r .state <<<"$chosen") != present && $(jq -r .generated <<<"$chosen") != null ]]; then
    die "\`$name\` is generated: create it with \`$(jq -r .generated <<<"$chosen")\`."
  fi

  case $format in
  yaml | json)
    echo "secret: \`$name\` of $(jq -r .entity <<<"$chosen") is \`$key\` in $file${description:+$'\n'  ${description//$'\n'/$'\n'  }}" >&2
    # Describe every secret declared from this file. In a new one, add all their
    # keys but other optional ones, as an empty login password must not be
    # saved; otherwise only the key of the secret named.
    fields=$(jq -c --arg file "$file" --arg key "$key" --argjson new "$([[ -e $file ]] && echo false || echo true)" '
      map(select(.file == $file and .key != "")
        | {key, description, add: (.key == $key or ($new and (.optional | not)))})
      | unique_by(.key)' <<<"$secrets")
    describe "$file" "$format" "$fields" "$description"
    edit "$file"
    ;;
  *)
    echo "secret: \`$name\` of $(jq -r .entity <<<"$chosen") is all of $file${description:+$'\n'  ${description//$'\n'/$'\n'  }}" >&2
    describe "$file" "$format" "[]" "$description"
    edit "$file" --input-type "$format" --output-type "$format"
    ;;
  esac
}

case ${1:-} in
"" | --all) list "$@" ;;
*/*) edit "$@" ;;
*)
  [[ $# -le 2 ]] || die "usage: just secret <name> [<host> | <user>@<host>]."
  by_name "$@"
  ;;
esac
