{
  den.aspects.dev.terminal.yazi.plugins.smart-enter = {
    description = "Yazi plugin to smartly enter directories or open files.";

    hm = {pkgs, ...}: {
      programs.yazi = {
        plugins.smart-enter.package = pkgs.yaziPlugins.smart-enter;

        keymap.mgr.prepend_keymap = [
          {
            on = [
              "l"
            ];
            run = "plugin smart-enter";
            desc = "Enter the child directory or open file, smartly";
          }
        ];
      };
    };
  };
}
