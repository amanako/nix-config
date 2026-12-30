{zen-browser, ...}: {
  zen-browser.spaces.examples = {
    description = ''
      Example aspect demonstrating usage of zen containers.
      Using zenProfileSettings quirk automatically assembles and
      builds all of them. Since they are commonly used with containers,
      it is recommended to take a look at `zen-browser.containers.example` aspect too.
    '';

    includes = [zen-browser.entry];

    zenProfileSettings = {
      spacesForce = true;

      spaces = {
        "Personal" = {
          icon = "✨";
          position = 1000;
          container = 1;
        };

        "Work" = {
          icon = "💼";
          position = 2000;
          container = 2;
        };
      };
    };
  };
}
