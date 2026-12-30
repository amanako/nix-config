{den, ...}: {
  flake-file.inputs.vicinae-extensions = {
    url = "github:vicinaehq/extensions";
    # Same vicinae as ours. Its own copy brought a second numen and soulver-cpp,
    # which nix-auto-follow pointed at ours and nix split again on every `just fw`.
    inputs.vicinae.follows = "vicinae";
  };

  den.aspects.ui.launchers.vicinae.with-extensions = {
    includes = [den.aspects.ui.launchers.vicinae];

    hm = {inputs', ...}: {
      programs.vicinae.extensions = with inputs'.vicinae-extensions.packages; [
        nix
      ];
    };
  };
}
