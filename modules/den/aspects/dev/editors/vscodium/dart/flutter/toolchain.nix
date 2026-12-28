{lib, ...}: {
  den.aspects.dev.editors.vscodium.dart.flutter.toolchain = {
    description = ''
      Flutter, with the Dart SDK it bundles and the toolchains for Linux and web.
      Other targets are aspects of their own (`dev.editors.vscodium.dart.flutter.android`), contributing to the
      `flutterToolchains` quirk. Toolchains are only visible to `flutter`, so projects can bring their own.
    '';

    persistUser.directories = [
      ".config/flutter"
      ".pub-cache"
    ];

    hm = {
      user,
      pkgs,
      flutterToolchains,
      ...
    }: let
      sdk = pkgs.flutter.override {
        supportedTargetFlutterPlatforms =
          ["universal" "linux" "web"]
          ++ lib.concatMap (toolchain: toolchain.targets or []) flutterToolchains
          |> lib.unique;
      };

      wrapperArgs =
        ["--set-default" "CHROME_EXECUTABLE" (lib.getExe pkgs.chromium)]
        ++ lib.concatMap (toolchain: (toolchain.wrapperArgs or (_: [])) {inherit pkgs user;}) flutterToolchains
        |> lib.escapeShellArgs;

      # The whole SDK is linked, not just the binary: editors look for the
      # rest of it next to the `flutter` they find on `PATH`.
      flutter = pkgs.symlinkJoin {
        name = "flutter-with-toolchains-${sdk.version}";
        paths = [sdk];
        nativeBuildInputs = [pkgs.makeWrapper];

        postBuild = ''
          [ -e "$out/.git" ] || ln -s ${sdk}/.git "$out/.git"
          wrapProgram "$out/bin/flutter" --set-default FLUTTER_ROOT "$out" ${wrapperArgs}
        '';
      };
    in {
      # Only the commands go on the profile: the files at the root of the SDK
      # (`.gitignore`, `README.md`, ...) collide with other packages'. Editors
      # still find the SDK by resolving the link.
      home.packages = [
        (pkgs.runCommandLocal "flutter-commands-${sdk.version}" {} ''
          mkdir -p "$out/bin"
          ln -s ${flutter}/bin/{flutter,dart} "$out/bin"
        '')
      ];
    };
  };
}
