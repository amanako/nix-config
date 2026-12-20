{
  den.aspects.dev.shells.bash = {
    description = "GNU Bourne Again SHell — the classic interactive shell.";

    # The fallback shell, also for users without Home Manager.
    entityKinds = ["user"];

    persistUser.files = [
      ".bash_history"
    ];

    hm.programs.bash = {
      enable = true;
    };
  };
}
