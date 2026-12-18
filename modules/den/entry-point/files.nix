# Files generated from Nix but committed, because other tools read them:
# `perSystem.files.file.<path>.text`. `just files` writes them and a flake check
# per file fails once the committed copy is stale.
{
  inputs,
  lib,
  ...
}: {
  # Only the module is needed; as a flake it would lock its dev tooling too.
  flake-file.inputs.files = {
    url = "github:mightyiam/files";
    flake = false;
  };

  imports = ["${inputs.files}/flake-module.nix"];

  perSystem = {
    config,
    pkgs,
    ...
  }: let
    # `diff-generated <path> <current> <generated> [diff options]`: what writing
    # would change, shared by the writer and the checks. Exits with 1 if
    # anything would.
    diffGenerated = pkgs.writeShellApplication {
      name = "diff-generated";
      runtimeInputs = [pkgs.diffutils];
      text = ''
        path=$1 current=$2 generated=$3
        shift 3
        [ -e "$current" ] || current=/dev/null
        diff --unified "$@" \
          --label "$path (current)" --label "$path (generated)" \
          "$current" "$generated"
      '';
    };

    # Upstream's writer is silent, so show what it is about to change first.
    writeFiles = pkgs.writeShellApplication {
      name = "write-files";
      runtimeInputs = [
        diffGenerated
        pkgs.gitMinimal
      ];
      text = ''
        cd "$(git rev-parse --show-toplevel)"

        # Magenta, to stand out from the diff.
        note() {
          if [ -t 1 ]; then printf '\033[35m%s\033[0m\n' "$1"; else echo "$1"; fi
        }

        show() {
          local status=0
          diff-generated "$1" "$1" "$2" --color=auto || status=$?
          case $status in
            0) echo "$1: up to date" ;;
            1) note "$1: updating" ;;
            *) exit "$status" ;;
          esac
        }

        ${config.files.file
          |> lib.mapAttrsToList (path: file: "show ${lib.escapeShellArgs [path "${file.source}"]}")
          |> lib.concatStringsSep "\n"}

        ${lib.getExe config.files.writer.drv}
      '';
    };

    mkCheck = path: file: let
      committed = inputs.self + "/${path}";
      current =
        if builtins.pathExists committed
        then
          builtins.path {
            name = "current";
            path = committed;
          }
        else "/dev/null";
    in
      pkgs.runCommandLocal "generated-file-check" {nativeBuildInputs = [diffGenerated];} ''
        if ! diff-generated ${lib.escapeShellArgs [path "${current}" "${file.source}"]} --color=always; then
          # Nix drops the colour when it isn't printing to a terminal.
          printf '\033[35m%s\033[0m\n' ${lib.escapeShellArg "${path}: out of date, run `just files`"}
          exit 1
        fi
        touch $out
      '';
  in {
    # Replaced below by checks printing the same diff as the writer; upstream's
    # compare in the opposite direction.
    files.checks.enable = false;

    checks =
      config.files.file
      |> lib.mapAttrs' (path: file: lib.nameValuePair "files:${path}" (mkCheck path file));

    apps.write-files = {
      type = "app";
      program = lib.getExe writeFiles;
      meta.description = "Write all generated files, showing what changes";
    };
  };
}
