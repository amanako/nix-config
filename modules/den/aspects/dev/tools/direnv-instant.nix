{
  amanako,
  den,
  inputs,
  ...
}: {
  flake-file.inputs.direnv-instant.url = "github:Mic92/direnv-instant";

  den.aspects.dev.tools.direnv-instant = {
    description = ''
      Non-blocking direnv integration daemon that provides
      instant shell prompts by running direnv asynchronously in the background.
    '';

    includes = [
      den.aspects.dev.tools.direnv
    ];

    hm = {
      host,
      user,
      lib,
      ...
    }:
      lib.recursiveUpdate {
        imports = [
          inputs.direnv-instant.homeModules.direnv-instant
        ];

        programs.direnv-instant = {
          enable = true;
          enableKittyIntegration =
            amanako.lib.includesAspect {
              inherit host;
              entity = user;
            }
            den.aspects.dev.terminal.kitty;
        };
      } {
        # The cached environment is replayed on every prompt, which overwrites
        # PATH changes made by a nested `nix shell`/`nix develop` (upstream #88).
        # The daemon still applies direnv's diff asynchronously, so only the
        # per-prompt cache replay is disabled. `settings.use_cache` alone is not
        # enough: it only sets the wrapper's environment, while the shell hook
        # reads the variable from the surrounding shell.
        home.sessionVariables.DIRENV_INSTANT_USE_CACHE = "0";
        programs.direnv-instant.settings.use_cache = false;
      };
  };
}
