{
  inputs,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  extraThemes = {
    "Catppuccin Mocha".vscode = {
      id = "Catppuccin.catppuccin-vsc";
      theme = "Catppuccin Mocha";
      version = "3.19.0";
    };
  };
in {
  flake-file.inputs.passenger.url = "github:IRefactoredThat/passenger";

  den.aspects.dev.editors.passenger = {
    description = ''
      Passenger, an IDE for C# and .NET, with the .NET SDK it builds and runs projects with.
      Anything else (settings, the Android SDK, ...) is set through `programs.passenger` in the user's `hm`.
    '';

    userSettings = {
      theme = mkOption {
        type = types.nullOr (types.enum (inputs.passenger.lib.themes ++ lib.attrNames extraThemes));
        default = null;
        example = "Harbour";
        description = ''
          Theme to use. Declares `settings.json`, making it read-only unless `programs.passenger.mutableSettings` is set.
          `null` leaves the theme, and the file, to Passenger.
        '';
      };

      dotnetSdk = mkOption {
        type = types.functionTo (types.nullOr (types.either types.package types.str));
        default = pkgs: pkgs.dotnet-sdk_11;
        defaultText = lib.literalExpression "pkgs: pkgs.dotnet-sdk_11";
        example = lib.literalExpression "pkgs: pkgs.dotnetCorePackages.combinePackages [ pkgs.dotnet-sdk_10 pkgs.dotnet-sdk_11 ]";
        description = ''
          Function taking nixpkgs and returning the .NET SDK to use: a package, or the absolute path of the folder
          holding `dotnet`. Returning `null` leaves Passenger to find one on the login shell's `PATH`.
        '';
      };

      claudeCodeIntegration = mkOption {
        type = types.bool;
        default = false;
        example = true;
        description = ''
          Whether to give Claude Code Passenger's tools, in every project.
          Installs Claude Code if `dev.terminal.claude-code` isn't included.
        '';
      };
    };

    hm = {
      user,
      pkgs,
      inputs',
      ...
    }: let
      cfg = user.settings.dev.editors.passenger;
    in {
      imports = [
        inputs.passenger.homeModules.default
      ];

      programs.passenger = {
        enable = true;
        dotnetSdk = cfg.dotnetSdk pkgs;
        inherit (cfg) theme;
        themes = lib.mkIf (cfg.theme != null) extraThemes;
        # Also enables `programs.claude-code`.
        claudeCode.enable = cfg.claudeCodeIntegration;
      };

      # Only a default, so the package of `dev.terminal.claude-code` wins where that is included.
      programs.claude-code.package = lib.mkIf cfg.claudeCodeIntegration (
        lib.mkDefault inputs'.llm-agents.packages.claude-code
      );
    };
  };
}
