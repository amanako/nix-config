# Reference: https://mozilla.github.io/policy-templates
{zen-browser, ...}: {
  zen-browser.policies = {
    includes = [zen-browser.entry];

    hm.programs.zen-browser.policies = {
      DontCheckDefaultBrowser = true;

      AutofillAddressEnabled = false;
      AutofillCreditCardEnabled = false;

      DisableFeedbackCommands = true;
      DisableFirefoxStudies = true;
      DisablePocket = true;
      DisableTelemetry = true;
      DisableFormHistory = true;
      DisablePasswordReveal = true;

      HardwareAcceleration = true;
      NoDefaultBookmarks = true;
      OfferToSaveLogins = false;

      EnableTrackingProtection = {
        Value = true;
        Locked = true;
        Cryptomining = true;
        Fingerprinting = true;
        EmailTracking = true;
      };

      EncryptedMediaExtensions = {
        Enabled = true;
        Locked = true;
      };

      ExtensionUpdate = false;
      PasswordManagerEnabled = false;
      PromptForDownloadLocation = true;

      UserMessaging = {
        Locked = true;
        ExtensionRecommendations = false;
        FeatureRecommendations = false;
        UrlbarInterventions = false;
        SkipOnboarding = true;
        MoreFromMozilla = true;
      };
    };
  };
}
