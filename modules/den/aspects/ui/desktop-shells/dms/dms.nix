{inputs, ...}: {
  imports = [(inputs.den.namespace "dms" false)];

  # Pinned: unmaintained here; probes (modules/checks/probes.nix) validate this revision.
  flake-file.inputs.dms.url = "github:AvengeMedia/DankMaterialShell/43255a46ea01e9d0de1fe8ce9897c0d71566b2a8";

  dms.entry = {
    description = "DankMaterialShell (DMS) — a feature-rich Wayland desktop shell.";

    hm = {
      imports = [
        inputs.dms.homeModules.dank-material-shell
      ];

      programs.dank-material-shell = {
        enable = true;
        # Systemd service provides better integration and 'dms restart' works
        systemd.enable = true;

        enableSystemMonitoring = true;
        enableVPN = false;
        enableDynamicTheming = true;
        enableAudioWavelength = true;
        enableCalendarEvents = true;
        enableClipboardPaste = true;

        clipboardSettings = {
          maxHistory = 50;
          maxEntrySize = 5242880;
          autoClearDays = 2;
          clearAtStartup = false;
          disabled = false;
          disableHistory = false;
          disablePersist = false;
        };
      };
    };
  };
}
