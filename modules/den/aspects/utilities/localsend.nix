{
  den.aspects.utilities.localsend = {
    description = "LocalSend — an open-source, cross-platform file sharing app.";

    provides.to-hosts.nixos.programs.localsend = {
      enable = true;
      openFirewall = true;
    };
  };
}
