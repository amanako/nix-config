{noctalia, ...}: {
  noctalia.settings.templates = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.theme.templates = {
      enable_builtin_templates = true;
      builtin_ids = [];
      enable_community_templates = true;
      community_ids = [];
    };
  };
}
