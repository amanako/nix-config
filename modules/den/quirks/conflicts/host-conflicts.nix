{lib, ...}: let
  inherit
    (lib)
    mkOption
    mkOptionType
    mergeOneOption
    isFunction
    types
    ;

  # Plain function type that keeps the function untouched. `types.functionTo`
  # would wrap it in a new lambda and lose `lib.functionArgs`, which matters if
  # the collector inspects `{ config, ... }:` style arguments.
  fnType = mkOptionType {
    name = "function";
    description = "function";
    check = isFunction;
    merge = mergeOneOption;
  };

  messageType = types.either types.str fnType;

  commonOptions = {
    subject = mkOption {
      type = types.listOf types.str;
      description = "Aspects the entry is about.";
    };
    target = mkOption {
      type = types.listOf types.str;
      description = "Aspects the subject conflicts with.";
    };
    message = mkOption {
      type = messageType;
      description = "Message string, or a function `{ subject, target }: string`.";
    };
  };

  warningEntry = types.submodule {
    options = commonOptions;
  };

  assertionEntry = types.submodule {
    options =
      commonOptions
      // {
        assertion = mkOption {
          type = types.bool;
          description = "Whether the assertion holds.";
        };
      };
  };
in {
  # Host-scope conflict declarations. Kept separate from userConflicts because
  # the host-aspects projection re-emits a host aspect's quirk keys into every
  # user scope. Folding host entries into the user-side userConflicts pipe
  # would resolve them against the user's Home Manager config (e.g. a
  # config-dependent assertion reading config.disko would throw). Host aspects
  # emit here; only the host schema's collector consumes it, so user scopes carry
  # the data inert.
  den.quirks.hostConflicts = {
    description = ''
      Host-scope conflict declarations between aspects.
      An attrset with `warnings` and `assertions`, each a list of entries.
      Warning entry: attribute set of:
      - subject (list of strings)
      - target (list of strings)
      - message (string or { subject, target } -> string).

      Assertion entry: attribute set of:
      - subject (list of strings)
      - target (list of strings)
      - assertion (bool)
      - message (string or { subject, target } -> string).
    '';

    type = types.submodule {
      options = {
        warnings = mkOption {
          type = types.listOf (types.either fnType warningEntry);
          default = [];
          description = "Warning entries, or functions returning a list of warning entries.";
        };

        assertions = mkOption {
          type = types.listOf (types.either fnType assertionEntry);
          default = [];
          description = "Assertion entries, or functions returning a list of assertion entries.";
        };
      };
    };
  };
}
