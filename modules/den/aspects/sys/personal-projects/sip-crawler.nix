{inputs, ...}: {
  flake-file.inputs.sip-crawler.url = "git+https://git.karatabi.org/amanako/sip-crawler";

  den.aspects.sys.personal-projects.sip-crawler = {
    description = "Configure crawler service for the SIP(studentski informacioni portal) service.";

    persistHost = {
      config,
      lib,
      ...
    }: {
      directories =
        config.services.sip-crawler.instances
        |> lib.mapAttrsToList (_: inst: inst.resultFileDir)
        |> lib.unique
        |> map (dir: {
          directory = dir;
          user = "sip-crawler";
          group = "sip-crawler";
          mode = "0755";
        });
    };

    nixos = {
      imports = [inputs.sip-crawler.nixosModules.default];
    };
  };
}
