{den, ...}: {
  den.aspects.isamu.fcitx5 = {
    includes = [
      den.aspects.utilities.fcitx5
    ];

    fcitx5Settings = {pkgs, ...}: {
      addons = with pkgs; [
        fcitx5-gtk
      ];

      groups = [
        "us"
        "rs-alternatequotes"
        "rs-latinalternatequotes"
      ];

      settings = {
        globalOptions = {
          Behavior = {
            ActiveByDefault = true;
            resetStateWhenFocusIn = "No";
            ShareInputState = "All";
            PreeditEnabledByDefault = true;
            ShowInputMethodInformation = true;
            showInputMethodInformationWhenFocusIn = false;
            CompactInputMethodInformation = true;
            ShowFirstInputMethodInformation = true;
            DefaultPageSize = 5;
            PreloadInputMethod = true;
            AllowInputMethodForPassword = false;
            ShowPreeditForPassword = false;
            AutoSavePeriod = 30;
          };

          # Hotkey settings
          Hotkey = {
            EnumerateWithTriggerKeys = true;
            EnumerateSkipFirst = true;
            ModifierOnlyKeyTimeout = 252;
          };

          "Hotkey/TriggerKeys"."0" = "Control+space";
          "Hotkey/AltTriggerKeys"."0" = "Shift_L";
          "Hotkey/EnumerateGroupForwardKeys"."0" = "Alt+space";
          "Hotkey/EnumerateGroupBackwardKeys"."0" = "Alt+Shift+space";
          "Hotkey/PrevCandidate"."0" = "Shift+Tab";
          "Hotkey/NextCandidate"."0" = "Tab";
        };
      };
    };
  };
}
