{
  den,
  lib,
  ...
}: let
  # Fold per-aspect conflict contributions ({ warnings = [...]; assertions = [...] })
  # into config.warnings / config.assertions for the given entity scope.
  collect = {
    entity,
    config,
    conflicts,
    quirk,
  }: let
    allWarnings = conflicts |> lib.concatMap (entry: entry.warnings or []);
    allAssertions = conflicts |> lib.concatMap (entry: entry.assertions or []);

    resolve = conflict: let
      fn =
        if builtins.isAttrs conflict && conflict ? __fn
        then conflict.__fn
        else conflict;
    in
      if builtins.isFunction fn
      then let
        fnArgs = lib.functionArgs fn;
        ctxArgs =
          entity
          // lib.optionalAttrs (fnArgs ? config) {
            inherit config;
          };
      in
        fn (ctxArgs
          // {
            inherit lib;
          })
      # A plain entry, which the quirk type also accepts.
      else [conflict];

    # The quirk type accepts a function entry without looking inside it, so
    # check what each function returned against the quirk's own type, in a
    # module evaluation of its own.
    typeChecked = kind: entries:
      (lib.evalModules {
        modules = [
          {
            _file = "conflicts-collector: entries resolved from ${quirk}.${kind}";
            options.resolved = lib.mkOption {type = den.quirks.${quirk}.type;};
            config.resolved.${kind} = entries;
          }
        ];
      })
      .config
      .resolved;

    # Fields are type-checked only when read, and an assertion that holds never
    # reads its message fields, so read them here.
    readFields = entry: lib.foldl' (acc: field: builtins.seq entry.${field} acc) entry ["subject" "target" "message"];

    checked = kind: entries: (typeChecked kind entries).${kind} |> map readFields;

    resolvedWarnings =
      allWarnings
      |> lib.concatMap resolve
      |> checked "warnings";

    resolvedAssertions =
      allAssertions
      |> lib.concatMap resolve
      |> checked "assertions";

    formatConflict = c: let
      args = {
        inherit (c) subject target;
      };
    in
      if builtins.isFunction c.message
      then c.message args
      else c.message;

    # Warnings are displayed after evaluation when placed in warnings list.
    # Additionally display warnings during evaluation.
    warnAll = msgs:
      msgs |> map (msg: lib.warn msg msg);
  in {
    config.warnings = resolvedWarnings |> map formatConflict |> warnAll;

    config.assertions =
      resolvedAssertions
      |> map (c: {
        inherit (c) assertion;
        message = formatConflict c;
      });
  };
in {
  den.aspects.basic.conflicts-collector = {
    description = ''
      Collects the conflicts aspects declare and turns them into warnings and assertions.
      Include in both schemas: the `nixos` lambda folds host-scope conflicts
      (from the `hostConflicts` quirk) into NixOS config, the `hm` lambda folds
      user-scope conflicts (from the `userConflicts` quirk) into Home Manager config.
    '';

    nixos = {
      hostConflicts,
      host,
      config,
      ...
    }:
      collect {
        conflicts = hostConflicts;
        quirk = "hostConflicts";
        inherit config;
        entity = {
          inherit host;
        };
      };

    hm = {
      userConflicts,
      host,
      user,
      config,
      ...
    }:
      collect {
        conflicts = userConflicts;
        quirk = "userConflicts";
        inherit config;
        entity = {
          inherit host user;
        };
      };
  };
}
