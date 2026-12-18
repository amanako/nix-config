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

# Rebuild and activate config of a host with nh and make it the default boot entry, defaults to current host
[group('config')]
rebuild-switch host=hostname:
    just fwrite
    nh os switch --accept-flake-config --ask --diff always --show-trace --hostname {{ host }}

# Rebuild config of a host with nh and make it the default boot entry, activated after reboot, defaults to current host
[group('config')]
rebuild-boot host=hostname:
    just fwrite
    nh os boot --accept-flake-config --ask --diff always --show-trace --hostname {{ host }}

# Test new config, defaults to current host
[group('config')]
test host=hostname:
    just fwrite
    nh os test --accept-flake-config --ask --diff always --show-trace --hostname {{ host }}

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
