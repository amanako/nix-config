{den, ...}: {
  den.aspects.dev.editors.vscodium.dart.flutter = {
    description = ''
      The Flutter extension for VSCodium, on top of the Dart one.
      It uses the `flutter` on `PATH`: include `dev.editors.vscodium.dart.flutter.toolchain`, or have the project bring one.
    '';

    includes = [
      den.aspects.dev.editors.vscodium.dart
    ];

    hm = {pkgs, ...}: {
      programs.vscodium.profiles.default.extensions = [pkgs.vscode-extensions.dart-code.flutter];
    };
  };
}
