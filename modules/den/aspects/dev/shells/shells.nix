{
  amanako,
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  # The aspects directly under `dev.shells`, by name.
  shells =
    den.aspects.dev.shells
    |> lib.filterAttrs (name: value: name != "default-shell-setter" && amanako.lib.aspectPath value != null);
in {
  # An option of the host at the aspect's path, and not in `hostSettings`: it
  # decides what users include, and `settings` only exist once all includes are
  # known, so reading it from there recurses infinitely.
  den.schema.host.options.dev.shells.fallback = mkOption {
    type = types.enum (lib.attrNames shells);
    default = "bash";
    example = "fish";
    description = ''
      Shell that `den.aspects.dev.shells` includes for users of this host who
      include none themselves. Not under `settings`, unlike other options of aspects,
      as it decides what is included.
    '';
  };

  den.aspects.dev.shells = {
    includes = [
      den.aspects.dev.shells.default-shell-setter

      # Den settles a condition the first time it holds, which could be before it
      # has seen the user's shells. `dev.shells` itself only counts as included
      # after its own includes, so the first time this never holds, and den asks
      # again once it knows everything else the user includes. Only what the host
      # sends its users (`provides.to-users`) comes later still: with a shell from
      # there, the user gets the fallback as well.
      ({host, ...}:
        den.lib.policy.when ({user, ...}:
          user.hasAspect den.aspects.dev.shells
          && !(shells |> lib.attrValues |> lib.any user.hasAspect))
        shells.${host.dev.shells.fallback})
    ];

    userSettings = {
      host,
      user,
      ...
    }: let
      # The fallback shell included above counts too.
      activeShells =
        shells
        |> lib.filterAttrs (_:
          amanako.lib.includesAspect {
            inherit host;
            entity = user;
          })
        |> lib.attrNames;
      cfg = user.settings.dev.shells;
    in {
      activeShells = mkOption {
        type = types.listOf types.str;
        default = activeShells;
        description = ''
          Shells the user includes, or only ${host.dev.shells.fallback} if they include none.
          Read this instead of asking for each shell's aspect.
        '';
        readOnly = true;
      };

      defaultShell = mkOption {
        default = lib.head activeShells;
        example = lib.last activeShells;
        type = types.enum (lib.unique (activeShells ++ [host.dev.shells.fallback]));
        description = ''
          Default login and user shell to use.
          The corresponding den.aspects.dev.shells.${cfg.defaultShell} must be included for shell to be registered here.
          When no shell is included, ${host.dev.shells.fallback} is used and included automatically.
        '';
      };
    };
  };
}
