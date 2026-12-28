{den, ...}: {
  den.aspects.dev.editors.vscodium.dart = {
    description = ''
      The Dart extension for VSCodium. It uses the `dart` on `PATH`, which Flutter's SDK also brings:
      include `dev.editors.vscodium.dart.flutter.toolchain`, or have the project bring one.
    '';

    includes = [
      den.aspects.dev.editors.vscodium
    ];

    hm = {pkgs, ...}: {
      programs.vscodium.profiles.default = {
        extensions = [pkgs.vscode-extensions.dart-code.dart-code];

        # What the extension offers to write itself, which it can't as the settings file is read-only.
        # It stops asking once there is a `[dart]` section. See https://dartcode.org/docs/recommended-settings/.
        userSettings."[dart]" = {
          "editor.formatOnSave" = true;
          "editor.formatOnType" = true;
          "editor.rulers" = [80];
          "editor.selectionHighlight" = false;
          "editor.tabCompletion" = "onlySnippets";
          "editor.wordBasedSuggestions" = "off";
        };
      };
    };
  };
}
