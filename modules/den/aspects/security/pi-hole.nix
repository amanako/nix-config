{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.security.pi-hole = {
    hostSettings = {
      listeningMode = mkOption {
        type = types.enum ["LOCAL" "ALL"];
        default = "LOCAL";
        example = "ALL";
        description = ''
          Pi-hole interface listening mode. `LOCAL` only accepts queries from
          addresses on a local subnet. Set to `ALL` when clients query from
          routed or VPN sources not on a local subnet (e.g. Tailscale), where
          `LOCAL` silently drops their queries. `ALL` permits queries from any
          source that can reach port 53, so only use it on trusted networks.
        '';
      };

      webPort = mkOption {
        type = types.port;
        default = 80;
        example = 8080;
        description = ''
          Local HTTP port for the Pi-hole web interface. Tailscale Serve
          terminates TLS and proxies to this port, so it must differ from the
          Tailscale Serve HTTPS port.
        '';
      };

      blocklists = mkOption {
        type = types.listOf types.str;
        default = [];
        example = [
          "0.0.0.0 ads.example.com"
          "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/pro-onlydomains.txt"
        ];
        description = ''
          URLs of blocklists to use. Pi-hole accepts fetched lists with one domain
          per line or hosts-file format.
        '';
      };
    };

    # These are the exact paths the FTL unit declares in its ReadWritePaths.
    persistHost = {config, ...}: let
      inherit (config.services.pihole-ftl) configDirectory stateDirectory;
    in {
      directories = [
        {
          directory = toString configDirectory;
          user = "pihole";
          group = "pihole";
          mode = "0700";
        }
        {
          directory = toString stateDirectory;
          user = "pihole";
          group = "pihole";
          mode = "0700";
        }
      ];
    };

    nixos = {
      host,
      config,
      pkgs,
      ...
    }: let
      inherit
        (lib)
        concatStringsSep
        getExe
        getExe'
        mkForce
        ;
      inherit
        (lib.strings)
        escapeShellArg
        ;

      cfg = host.settings.security.pi-hole;
      piholeCfg = config.services.pihole-ftl;
      piholePkg = piholeCfg.piholePackage;
      pihole = getExe piholePkg;
      jq = getExe pkgs.jq;
      curl = getExe pkgs.curl;
      kill = getExe' pkgs.procps "kill";
      sleep = getExe' pkgs.coreutils "sleep";
      systemctl = getExe' pkgs.systemd "systemctl";

      payloads =
        piholeCfg.lists
        |> map (
          list:
            builtins.toJSON {
              inherit (list) type enabled;
              address = list.url;
              comment = list.description;
            }
        );
    in {
      systemd.services.pihole-ftl-setup = {
        after = [
          "time-sync.target"
        ];
        wants = [
          "time-sync.target"
        ];

        # nixpkgs re-adds every configured list on each start and treats FTL's
        # "already present" response as a failure. Check first so restarts stay
        # idempotent instead of leaving this oneshot unit permanently failed.
        script = mkForce ''
          set +u
          set -eo pipefail

          pihole="${pihole}"
          jq="${jq}"

          ${curl} --retry 3 --retry-delay 5 ${escapeShellArg (toString piholeCfg.macvendorURL)} -o ${escapeShellArg (toString piholeCfg.settings.files.macvendor)} || echo "Failed to download MAC database from ${piholeCfg.macvendorURL}"

          if [ ! -f ${escapeShellArg (toString piholeCfg.settings.files.gravity)} ]; then
            $pihole -g
            ${kill} -s SIGRTMIN "$(${systemctl} show --property MainPID --value pihole-ftl.service)"
          fi

          source ${piholePkg}/share/pihole/advanced/Scripts/api.sh
          source ${piholePkg}/share/pihole/advanced/Scripts/utils.sh

          any_failed=0

          addList() {
            local payload="$1" address type existing result error id

            echo "Adding list: $payload"
            address=$($jq -r '.address' <<< "$payload")
            type=$($jq -r '.type' <<< "$payload")

            existing=$(GetFTLData "lists?type=$type" | $jq -r --arg address "$address" '.lists[]? | select(.address == $address) | .id')
            if [[ -n "$existing" ]]; then
              echo "List already present with ID $existing, skipping."
              return
            fi

            result=$(PostFTLData "lists?type=$type" "$payload")
            error=$($jq -r '.error // empty' <<< "$result")
            if [[ -n "$error" ]]; then
              echo "Error: $error"
              any_failed=1
              return
            fi

            id=$($jq -r '.lists.[].id? // empty' <<< "$result")
            if [[ -z "$id" ]]; then
              error=$($jq -r '.processed.errors.[].error // empty' <<< "$result")
              echo "Error: $error"
              any_failed=1
              return
            fi

            echo "Added list ID $id: $result"
          }

          for _ in 1 2 3; do
            (TestAPIAvailability) && break
            echo "Retrying API shortly..."
            ${sleep} .5s
          done

          LoginAPI

          ${concatStringsSep "\n" (map (payload: "addList ${escapeShellArg payload}") payloads)}

          $pihole -g
          exit $any_failed
        '';
      };

      services = {
        pihole-ftl = {
          enable = true;
          openFirewallDNS = true;
          openFirewallWebserver = true;
          settings = {
            dns = {
              upstreams = [
                "9.9.9.9"
                "149.112.112.112"
                "2620:fe::fe"
                "2620:fe::9"
              ];
              inherit (cfg) listeningMode;
            };

            dhcp.ipv6 = true;

            webserver = {
              port = toString cfg.webPort;

              api.prettyJSON = true;
            };

            misc.extraLogging = true;
            dns.dnssec = false;
          };

          lists =
            cfg.blocklists
            |> lib.map (
              url: {
                enabled = true;
                type = "block";
                inherit url;
              }
            );
        };

        pihole-web = {
          enable = true;
          ports = [(toString cfg.webPort)];
        };
      };
    };
  };
}
