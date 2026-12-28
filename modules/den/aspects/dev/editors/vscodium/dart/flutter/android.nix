{
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  # Versions Flutter's project template and its Gradle plugin ask for
  # (`FlutterExtension.kt`). Check them when Flutter is bumped.
  buildTools = "36.0.0";
  ndk = "28.2.13676358";
  cmake = "3.22.1";

  platformsOf = user: user.settings.dev.editors.vscodium.dart.flutter.android.platforms;

  mkAndroidSdk = {
    pkgs,
    user,
  }:
    ((pkgs.androidenv.override {licenseAccepted = true;}).composeAndroidPackages {
      platformVersions = platformsOf user;
      buildToolsVersions = [buildTools];
      includeNDK = true;
      ndkVersions = [ndk];
      cmakeVersions = [cmake];
      includeEmulator = true;
      includeSystemImages = true;
      systemImageTypes = ["google_apis"];
      abiVersions = ["x86_64"];
    })
    .androidsdk;
in {
  den.aspects.dev.editors.vscodium.dart.flutter.android = {
    description = ''
      Android support for Flutter: the Android SDK, NDK, emulator, adb and a JDK. Takes about 10 GB, half of it the emulator.
      Including this accepts the Android SDK licence.
    '';

    includes = [
      den.aspects.dev.editors.vscodium.dart.flutter.toolchain
    ];

    userSettings = {
      platforms = mkOption {
        type = types.nonEmptyListOf types.str;
        default = ["36"];
        example = ["35" "36"];
        description = ''
          Android API levels to install. The SDK is read-only, so Gradle can't download missing ones:
          add the level here when a project or plugin compiles against another. Each also gets an emulator image.
        '';
      };
    };

    persistUser.directories = [
      ".android"
      ".gradle"
    ];

    flutterToolchains = {
      targets = ["android"];

      wrapperArgs = {pkgs, ...} @ args: let
        androidHome = "${mkAndroidSdk args}/libexec/android-sdk";
      in [
        "--set-default"
        "ANDROID_HOME"
        androidHome
        "--set-default"
        "JAVA_HOME"
        "${pkgs.jdk21.home}"
        # The aapt2 Gradle downloads doesn't run on NixOS.
        "--prefix"
        "GRADLE_OPTS"
        " "
        "-Dorg.gradle.project.android.aapt2FromMavenOverride=${androidHome}/build-tools/${buildTools}/aapt2"
      ];
    };

    hm = {
      user,
      pkgs,
      ...
    }: {
      # What `den.batteries.unfree` sets, which can't be used here: `includes`
      # can't depend on settings. nixpkgs checks each component under both names.
      unfree.packages =
        [
          "build-tools"
          "cmake"
          "cmdline-tools"
          "emulator"
          "ndk"
          "platform-tools"
          "platforms"
          "tools"
        ]
        ++ map (platform: "system-image-${platform}-google_apis-x86_64") (platformsOf user)
        |> lib.concatMap (name: [name "android-sdk-${name}"]);

      # adb, emulator, avdmanager, ...
      home.packages = [(mkAndroidSdk {inherit pkgs user;})];
    };
  };
}
