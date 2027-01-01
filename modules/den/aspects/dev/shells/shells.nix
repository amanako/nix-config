{
  amanako,
  den,
  lib,
  ...
}: let
  fallbackShell = "bash";

  # The aspects directly under `dev.shells`, by name.
  shells =
    den.aspects.dev.shells
    |> lib.filterAttrs (name: value: name != "default-shell-setter" && amanako.lib.aspectPath value != null);
in {
  den.aspects.dev.shells = {
    includes = [
      den.aspects.dev.shells.default-shell-setter

      # Den settles a condition the first time it holds, which could be before it
      # has seen the user's shells. `dev.shells` itself only counts as included
      # after its own includes, so the first time this never holds, and den asks
      # again once it knows everything else the user includes. Only what the host
      # sends its users (`provides.to-users`) comes later still: with a shell from
      # there, the user gets the fallback as well.
      (den.lib.policy.when ({user, ...}:
          user.hasAspect den.aspects.dev.shells
          && !(shells |> lib.attrValues |> lib.any user.hasAspect))
        den.aspects.dev.shells.${fallbackShell})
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
      activeShells = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = activeShells;
        description = ''
          Shells the user includes, or only ${fallbackShell} if they include none.
          Read this instead of asking for each shell's aspect.
        '';
        readOnly = true;
      };

      defaultShell = lib.mkOption {
        default = lib.head activeShells;
        example = lib.last activeShells;
        type = lib.types.enum (lib.unique (activeShells ++ [fallbackShell]));
        description = ''
          Default login and user shell to use.
          The corresponding den.aspects.dev.shells.${cfg.defaultShell} must be included for shell to be registered here.
          When no shell is included, ${fallbackShell} is used and included automatically.
        '';
      };
    };
  };
}
