{
  den,
  lib,
  ...
}: {
  # Credits: https://www.grailbox.com/2023/07/autostart-zellij-in-nushell/.
  den.aspects.dev.shells.nushell.zellij = {
    # Its content is in the condition below, so it can't be told from that.
    entityKinds = ["user"];

    includes = [
      (den.lib.policy.when ({user, ...}: let
        dependencies = [
          den.aspects.dev.terminal.zellij
          den.aspects.dev.shells.nushell
        ];
      in
        dependencies |> builtins.all user.hasAspect) {
        hm = {user, ...}: let
          cfg = user.settings.dev.terminal.zellij;
        in {
          programs.nushell.extraConfig = ''
            $env.ZELLIJ_AUTO_ATTACH = ${lib.boolToString cfg.autoAttach}
            $env.ZELLIJ_AUTO_EXIT = ${lib.boolToString cfg.autoExit}

            if $env.ZELLIJ_AUTO_ATTACH {
              def start_zellij [] {
                # Don't start kitty quick access terminal in zellij since that isn't intended usage.
                if 'ZELLIJ' not-in ($env | columns) and 'KITTY_QUICK_ACCESS' not-in ($env | columns) {
                  zellij attach -c

                  if 'ZELLIJ_AUTO_EXIT' in ($env | columns) and $env.ZELLIJ_AUTO_EXIT {
                    exit
                  }
                }
              }

              start_zellij
            }
          '';
        };
      })
    ];
  };
}
