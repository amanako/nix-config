{
  den.aspects.dev.editors.vscodium = {
    description = ''
      VSCodium, the open source build of VS Code. Language support comes from aspects of its own, e.g. `dev.editors.vscodium.dart.flutter`.
    '';

    persistUser.directories = [
      ".config/VSCodium"
      ".vscode-oss"
    ];

    hm.programs.vscodium = {
      enable = true;

      # Updates come from nixpkgs.
      profiles.default = {
        enableUpdateCheck = false;
        enableExtensionUpdateCheck = false;
      };
    };
  };
}
