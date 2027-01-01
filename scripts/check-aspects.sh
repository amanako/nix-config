#!/usr/bin/env bash
# Evaluate every aspect as the only one its host or user includes, to find the
# ones that need another aspect without including it. What an aspect needs from
# its entity (settings, a filesystem) is in modules/checks/_aspects-alone.nix.
# Also evaluates the probes (modules/checks/probes.nix), aspects tried together
# or without one they integrate with, as `probes.<name>`.
#
# Usage: check-aspects.sh [path]
#   path        Only aspects whose path starts with it, e.g. `nixvim.plugins`,
#               or only the probes with `probes`.
#   JOBS=n      Evaluate n at once. Each takes about 2 GB of memory.
#   SHARD=i/n   Evaluate only the i-th of n parts, as CI does.
set -euo pipefail

prefix="${1:-}"
prefix="${prefix#den.aspects.}"
prefix="${prefix//./\/}"
shard="${SHARD:-1/1}"

if [ -z "${JOBS:-}" ]; then
  JOBS=$(awk '/^MemAvailable/ {print int($2 / 1024 / 1024 / 2)}' /proc/meminfo)
  cores=$(nproc)
  JOBS=$((JOBS > cores ? cores : JOBS))
  JOBS=$((JOBS < 1 ? 1 : JOBS))
fi

packages=".#legacyPackages.x86_64-linux"
logs=$(mktemp -d)
trap 'rm -rf "$logs"' EXIT
export packages logs

all=$(nix --accept-flake-config eval --raw "$packages" --apply \
  '{aspectsAlone, probes, ...}: let
    lines = kind: prefix: set: map (name: "${kind} ${prefix}${name}\n") (builtins.attrNames set);
  in
    builtins.concatStringsSep "" (
      lines "probe" "probes/" probes
      ++ builtins.concatMap (kind: lines kind "" aspectsAlone.${kind}) (builtins.attrNames aspectsAlone)
    )')

aspects=$(awk -v prefix="$prefix" -v shard="${shard%/*}" -v shards="${shard#*/}" \
  'index($2, prefix) == 1 && n++ % shards == shard - 1' <<<"$all")

if [ -z "$aspects" ]; then
  echo "No aspect starts with \`${1:-}\`." >&2
  exit 1
fi

check() {
  local kind="$1" aspect="$2"
  local log="$logs/$kind-${aspect//\//.}"
  local output="aspectsAlone.$kind.\"$aspect\""
  if [ "$kind" = probe ]; then
    output="probes.\"${aspect#probes/}\""
  fi
  if nix --accept-flake-config eval --raw "$packages.$output" >/dev/null 2>"$log"; then
    echo "ok      $kind ${aspect//\//.}"
    rm "$log"
  else
    echo "FAILED  $kind ${aspect//\//.}"
  fi
}
export -f check

echo "Evaluating $(grep -vc '^probe ' <<<"$aspects") aspects alone and $(grep -c '^probe ' <<<"$aspects") probes, $JOBS at once."
xargs -P "$JOBS" -L 1 bash -c 'check "$@"' _ <<<"$aspects"

failed=("$logs"/*)
if [ ! -e "${failed[0]}" ]; then
  echo "Everything works."
  exit 0
fi

for log in "${failed[@]}"; do
  name="${log##*/}"
  if [[ $name == probe-* ]]; then
    printf '\n== %s (modules/checks/probes.nix)\n' "${name#*-}"
  else
    printf '\n== %s (as the only aspect of a %s)\n' "${name#*-}" "${name%%-*}"
  fi
  # The last error is the cause, the ones before it only lead there.
  tac "$log" | awk '{print} /^ *error:/ {exit}' | tac
done
printf '\n%s failed. Include what they need in the aspect, or, if only the host or user can\n' "${#failed[@]}"
echo "provide it (a setting, a filesystem), add it to modules/checks/_aspects-alone.nix."
echo "If it is only meant for a host or a user, set \`entityKinds\` on the aspect itself."
exit 1
