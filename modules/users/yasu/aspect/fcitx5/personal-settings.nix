{
  den.aspects.yasu.fcitx5.personal-settings = {
    fcitx5Settings.settings.globalOptions = {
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
}
