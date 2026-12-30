#!/usr/bin/env bash
#
# The editor `secret.sh` has sops start: prepares the decrypted file sops wrote to
# $1, then opens the real editor on it. The keys to fill in are added, each
# below a comment describing it; a file that can't hold comments shows the
# description in lines at the top, removed again afterwards. Without changes
# sops gets back exactly what it wrote, so it saves nothing.
#
# Reads from the environment:
#   SECRET_EDITOR       the real editor, with any options
#   SECRET_STATE        a directory for the length of one `sops edit`
#   SECRET_FORMAT       format of the secret, as sops names it
#   SECRET_NEW          non-empty when the file doesn't exist yet
#   SECRET_FIELDS       JSON array of {key, description, add}; `add` a missing key
#   SECRET_DESCRIPTION  for formats without comments
set -euo pipefail
shopt -s inherit_errexit

file=$1
marker="#: "

open() {
  # Like sops, allow options in the variable.
  eval "$SECRET_EDITOR \"\$file\""
}

# Contents travel through variables, never through further files. The `x` keeps
# trailing newlines, which `$(...)` drops.
content() {
  cat "$file"
  printf x
}

# Variables can't hold NUL bytes, so leave a real binary file alone.
if [[ $(tr -d '\0' <"$file" | wc -c) -ne $(wc -c <"$file") ]]; then
  open
  exit
fi

# Sops starts the editor again when it can't parse the result. Keep what was
# typed then.
again=
[[ ! -e $SECRET_STATE/opened ]] || again=1
touch "$SECRET_STATE/opened"

original=$(content)
body=${original%x}
# Instead of sops' example.
[[ -z $SECRET_NEW || -n $again ]] || body=

# The body with the keys and comments of SECRET_FIELDS.
with_fields() {
  local body=$1 field path description
  while IFS= read -r field; do
    path=$(jq -r '.key | split("/") | map("[" + tojson + "]") | "." + join("")' <<<"$field")
    export path
    if [[ $(yq 'eval(strenv(path)) | tag' <<<"$body") == "!!null" ]]; then
      [[ $(jq -r .add <<<"$field") == true ]] || continue
      body=$(yq -I4 'eval(strenv(path)) = ""' <<<"$body")
      # What yq makes of an empty file starts with an empty line.
      body=${body#$'\n'}
    fi
    description=$(jq -r .description <<<"$field")
    [[ -n $description ]] || continue
    # Find the key by its indentation, as yq miscounts lines below comments.
    # Leave a comment that is already there.
    body=$(description=$description keys=$(jq -r .key <<<"$field") awk '
      BEGIN { depth = split(ENVIRON["keys"], keys, "/"); at = 1; parent = -1 }
      {
        match($0, /^ */)
        indent = RLENGTH
        name = substr($0, indent + 1)
        gsub(/"/, "", name)
        if (at <= depth && (at == 1 ? indent == 0 : indent > parent) && index(name, keys[at] ":") == 1) {
          if (at == depth && previous !~ /^ *#/) {
            count = split(ENVIRON["description"], lines, "\n")
            for (i = 1; i <= count; i++) print substr($0, 1, indent) "# " lines[i]
          }
          at++
          parent = indent
        }
        print
        previous = $0
      }' <<<"$body")
  done < <(jq -c '.[]' <<<"$SECRET_FIELDS")
  printf '%s\n' "$body"
}

header=
if [[ $SECRET_FORMAT == yaml ]]; then
  if [[ -z $again ]]; then
    body=$(with_fields "$body"; printf x)
    body=${body%x}
  fi
else
  if [[ -n $SECRET_NEW && -z $again && $SECRET_FORMAT == json ]]; then
    body=$(jq 'reduce .[].key as $key ({}; setpath($key | split("/"); ""))' <<<"$SECRET_FIELDS")$'\n'
  fi
  if [[ -n $SECRET_DESCRIPTION ]]; then
    header="$SECRET_DESCRIPTION
(Lines starting with \"$marker\" at the top aren't saved.)"
    header=$marker${header//$'\n'/$'\n'$marker}$'\n'
  fi
fi

printf '%s' "$header$body" >"$file"
open

result=$(content)
result=${result%x}
if [[ -n $header ]]; then
  while [[ $result == "$marker"* ]]; do
    [[ $result == *$'\n'* ]] || result+=$'\n'
    result=${result#*$'\n'}
  done
fi

if [[ -z $again && $result == "$body" ]]; then
  printf '%s' "${original%x}" >"$file"
else
  printf '%s' "$result" >"$file"
fi
