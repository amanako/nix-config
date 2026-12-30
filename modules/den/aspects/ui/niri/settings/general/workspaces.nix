{niri, ...}: {
  niri.workspaces = {
    includes = [niri.entry];

    niriSettings.workspaces = {
      "dev" = {};
      "gaming" = {};
    };
  };
}
