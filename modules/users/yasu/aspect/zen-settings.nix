{
  den.aspects.yasu.zen-settings = {
    description = ''
      "Additional zen browser settings for yasu."
    '';

    zenProfileSettings = {
      settings = {
        "font.cjk_pref_fallback_order" = "ja,zh-cn,zh-hk,zh-tw,ko";
        "font.default.ja" = "serif";
      };

      containersForce = true;
      containers = {
        "Personal" = {
          id = 1;
          color = "purple";
          icon = "fingerprint";
        };

        "College" = {
          id = 2;
          color = "orange";
          icon = "briefcase";
        };

        "JP" = {
          id = 3;
          color = "green";
          icon = "gift";
        };

        "Dev" = {
          id = 4;
          color = "pink";
          icon = "cart";
        };

        "Other" = {
          id = 5;
          color = "turquoise";
          icon = "fingerprint";
        };
      };

      spacesForce = true;
      spaces = {
        "Personal" = {
          icon = "☕";
          position = 1;
          container = 1;
        };

        "College" = {
          icon = "🎓";
          position = 2;
          container = 2;
        };

        "JP" = {
          icon = "🈳";
          position = 3;
          container = 3;
        };

        "Dev" = {
          icon = "🖥️";
          position = 4;
          container = 4;
        };

        "Other" = {
          icon = "✨";
          position = 5;
          container = 5;
        };
      };
    };
  };
}
