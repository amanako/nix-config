{
  amanako,
  den,
  ...
}: {
  den.aspects.dev.editors.helix = {
    description = "Modern modal text editor with built-in LSP and tree-sitter support.";

    hm = {
      host,
      user,
      pkgs,
      lib,
      ...
    }: {
      programs.helix = {
        enable = true;
        defaultEditor = user.preferences.editor == "hx";
        package =
          lib.mkIf (amanako.lib.includesAspect {
              inherit host;
              entity = user;
            }
            den.aspects.extra.bleeding-edge.chaotic)
          pkgs.evil-helix_git;
        ignores = [
          ".build/"
          "!.gitignore"
        ];
      };
    };
  };
}
