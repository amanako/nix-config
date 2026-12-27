{lib, ...}: {
  den.aspects.sys.restic.server.notify = {
    description = "Shows users of a restic server which hosts stopped backing up to it. Sent to them by the server.";

    hm = {pkgs, ...}: {
      systemd.user = {
        services.restic-server-notify = {
          Unit = {
            Description = "Notify about hosts that stopped backing up";
            # One of them: only in a graphical session.
            ConditionEnvironment = ["|WAYLAND_DISPLAY" "|DISPLAY"];
            ConditionPathExists = "/run/restic-server-age/report";
          };
          Service = {
            Type = "oneshot";
            ExecStart = pkgs.writeShellScript "restic-server-notify" ''
              exec ${lib.getExe' pkgs.libnotify "notify-send"} --urgency=critical --app-name=restic \
                "Backups are out of date" "$(< /run/restic-server-age/report)"
            '';
          };
        };

        timers.restic-server-notify = {
          Unit.Description = "Notify about hosts that stopped backing up";
          Timer = {
            OnStartupSec = "15min";
            OnUnitActiveSec = "6h";
          };
          Install.WantedBy = ["timers.target"];
        };
      };
    };
  };
}
