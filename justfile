# Display all recipes
[private]
help:
    just --list

# Update flake inputs using "write-flake" app of flake-file
[group('flake')]
fwrite:
    nix --accept-flake-config run .#write-flake

# Update one or more flake inputs, all when no inputs specified
[group('flake')]
fupdate *inputs:
    just fwrite
    nix --accept-flake-config flake update -L {{ inputs }} --flake .
    just fwrite

# Run flake checks
[group('flake')]
fcheck:
    nix flake check -L --accept-flake-config --show-trace --all-systems

# Write the generated files that are committed (.sops.yaml)
[group('config')]
files:
    nix --accept-flake-config run .#write-files

# Create or edit an encrypted secret, e.g. assets/users/<user>/secrets/<name>.yaml
[group('secrets')]
secret path *args:
    #!/usr/bin/env bash
    set -euo pipefail
    mkdir -p "$(dirname "{{ path }}")"
    # sops exits with 200 when the file was left unchanged.
    nix run nixpkgs#sops -- edit {{ args }} "{{ path }}" || [ $? -eq 200 ]
    # Nix only sees tracked files. Nothing to add if a new file wasn't saved.
    if [ -e "{{ path }}" ]; then
      git add "{{ path }}";
    fi

# Create a user's account on their Anki sync server: a generated password, encrypted for both sides
[group('secrets')]
anki-sync-secret user_at_host:
    ./scripts/anki-sync-secret.sh "{{ user_at_host }}"

# Create the password a host logs in to its restic server with, encrypted, and print the hash for the server
[group('secrets')]
restic-secret host:
    ./scripts/restic-secret.sh "{{ host }}"

# Regenerate .sops.yaml and give its current recipients access to every secret (doesn't change the secrets or their data keys)
[group('secrets')]
secrets-sync:
    #!/usr/bin/env bash
    set -euo pipefail
    just files
    git add .sops.yaml
    failed=0
    # Up-to-date files need no key; the others need one that can decrypt them.
    while IFS= read -r file; do
      nix run nixpkgs#sops -- updatekeys --yes "$file" || { echo "not updated: $file" >&2; failed=1; }
    done < <(git ls-files 'assets/hosts/*/secrets/*' 'assets/users/*/secrets/*')
    exit "$failed"

# Write this machine's nixos-facter report for a host, stripping serial numbers for privacy (run as root)
[group('config')]
facter host=hostname:
    #!/usr/bin/env bash
    set -euo pipefail
    # Read the whole report first: a failed run must not truncate the old one.
    report=$(nix run nixpkgs#nixos-facter)
    out=assets/hosts/{{ host }}/facter.json
    mkdir -p "$(dirname "$out")"
    nix run nixpkgs#jq -- --indent 2 'walk(if type == "object" then del(.serial) else . end)' <<<"$report" > "$out"
    # Leave the report owned by whoever called sudo, not root.
    if [ -n "${SUDO_USER:-}" ]; then
      chown "$SUDO_USER": "$out";
    fi

# Rebuild and activate config of a host with nh and make it the default boot entry, defaults to current host (built on `builder`; `host` may be an SSH destination)
[group('config')]
rebuild-switch host=hostname builder=hostname diff="always": (_nh-os "switch" host builder diff)

# Rebuild config of a host with nh and make it the default boot entry, activated after reboot, defaults to current host (built on `builder`; `host` may be an SSH destination)
[group('config')]
rebuild-boot host=hostname builder=hostname diff="always": (_nh-os "boot" host builder diff)

# Test new config, defaults to current host (built on `builder`; `host` may be an SSH destination)
[group('config')]
test host=hostname builder=hostname diff="always": (_nh-os "test" host builder diff)

# `host` is this machine or an SSH destination (an alias, `user@host` or an address), and the configuration built is the one named
# after its hostname. nh elevates on the target unless the SSH user is root (sudo, or set `NH_ELEVATION_STRATEGY`).
# Diffing against a remote host needs `core.nix.nh.deploy-target` on it: use diff=auto until it is deployed.
_nh-os action host builder diff:
    #!/usr/bin/env bash
    set -euo pipefail
    just fwrite
    args=(--accept-flake-config --ask --diff "{{ diff }}" --show-trace)
    if [ "{{ host }}" = "{{ hostname }}" ]; then
      args+=(--hostname "{{ hostname }}")
    else
      # An alias or address doesn't name the configuration, so ask the target.
      args+=(--target-host "{{ host }}" --hostname "$(ssh "{{ host }}" uname -n)")
    fi
    if [ "{{ builder }}" != "{{ hostname }}" ]; then
      args+=(--build-host "{{ builder }}")
    fi
    nh os "{{ action }}" "${args[@]}"

# Copy persisted state into the persistent dir for a host, defaults to current host
[group('config')]
migrate host=hostname *args:
    nix --accept-flake-config run .#persist-migrate -- {{ host }} {{ args }}

# Run disko configuration for a host, defaults to current host
[group('packages')]
disko host=hostname *args:
    nix --accept-flake-config run .#diskoScripts.{{ host }} -- {{ args }}

# Build a raw SD card image for a host, defaults to current host
[group('packages')]
image host=hostname:
    nix --accept-flake-config build .#images.{{ host }} --print-build-logs

# Spin up a virtual machine for a host, defaults to current host
[group('packages')]
vm host=hostname:
    nix --accept-flake-config run .#vms.{{ host }}

# Enter nix repl with flake.nix from repo root
[group('packages')]
repl:
    nix --accept-flake-config repl .#

# Pull in changes from remote
[arg("branch", help="Branch to restore flake.nix and flake.lock files from")]
[group('flake')]
pull-flake branch="main":
    # Fetch latest commits
    git fetch origin

    # Fetch flake.lock
    git restore --source=origin/{{ branch }} -- flake.nix flake.lock

hostname := `uname -n`

alias h := help
alias fw := fwrite
alias fu := fupdate
alias rs := rebuild-switch
alias rb := rebuild-boot
alias d := disko
alias r := repl
alias pf := pull-flake
alias t := test
alias fc := fcheck
