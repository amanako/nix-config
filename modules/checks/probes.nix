# Probe evaluations: aspects that no real host or user includes are evaluated
# on throwaway hosts, so options that went stale upstream, or dependencies an
# aspect assumes but never includes, fail in CI instead of on the next machine
# that includes them.
#
# Probe hosts exist only in a second evaluation of this flake (`probed`), so
# they never reach the real outputs (`nixosConfigurations`, `packages.hosts`,
# images, deploy apps, cross-host policies). A probe forces the probe system's
# drvPath: everything is evaluated, nothing is built.
#
# Together they take several times as long as all other checks, so they aren't
# part of `flake check`. `just check-aspects` evaluates them, next to every aspect
# alone, and GitHub runs it on every push; `just check-aspects probes` evaluates
# only them.
{
  config,
  inputs,
  lib,
  ...
}: let
  probeSystem = "x86_64-linux";

  # Each probe becomes host `probe-<name>` with one primary user `probe`.
  # `host`/`user` list the aspects included at either scope; `hostSettings`/
  # `userSettings` supply settings those aspects require, and `userEntry` other
  # attributes of the user's entry. `knownFailure`
  # (a reason) marks a probe expected to fail: it passes while the evaluation
  # fails, and fails once that succeeds, so the marker gets removed.
  probes = {
    den,
    dms,
    nixvim,
    niri,
    noctalia,
    noctalia-shell,
    zen-browser,
    ...
  }: {
    # Small host features that don't conflict, evaluated together.
    host-extras.host = [
      den.aspects.core.boot.tweaks.plymouth
      den.aspects.core.boot.tweaks.silent
      den.aspects.core.display-managers.lemurs
      den.aspects.core.hardware.wireless-iwd
      den.aspects.core.nix.gc
      den.aspects.core.power-management.thermald
      den.aspects.core.power-management.auto-cpufreq
    ];

    facter = {
      host = [den.aspects.core.hardware.facter];
      hostSettings.core.hardware.facter.reportPath = ../../assets/hosts/kusunoki/facter.json;
    };

    raspberry-pi-sd-image = {
      system = "aarch64-linux";
      host = [den.aspects.core.hardware.raspberry-pi.sd-image];
      hostSettings.core.hardware.raspberry-pi.board = "raspberry-pi-4";
    };

    luks = {
      host = [
        den.aspects.core.disks.esp
        den.aspects.core.disks.root-btrfs
        den.aspects.core.disks.luks
      ];
      hostSettings.core.disks.devicePath = "/dev/probe";
    };

    ext4 = {
      host = [
        den.aspects.core.disks.esp
        den.aspects.core.disks.root-ext4
      ];
      hostSettings.core.disks.devicePath = "/dev/probe";
    };

    tailscale-forgejo = {
      host = [
        den.aspects.sys.tailscale-exposure.forgejo
        den.aspects.sys.tailscale-exposure.forgejo-ssh
      ];
      hostSettings = {
        sys.forgejo.user = "git";
        security.tailscale.tailnet = "tail000000.ts.net";
      };
    };

    # Reached directly, without any exposure.
    forgejo-ssh-direct = {
      host = [den.aspects.sys.forgejo.with-ssh];
      hostSettings.sys.forgejo = {
        user = "git";
        with-ssh = {
          listenAddress = "0.0.0.0";
          # Free here, as the probe has no `security.ssh`.
          listenPort = 22;
          endpoint.domain = "ssh.example.com";
          alias = "forgejo";
        };
      };
    };

    # Sops is opt-in: none of these may depend on it.
    without-sops = {
      host = [
        den.aspects.sys.cloudflared
        den.aspects.sys.grafana
        den.aspects.sys.harmonia
        den.aspects.sys.pi-hole.with-password
        den.aspects.security.tailscale.with-authkey
      ];
      hostSettings = {
        security.tailscale.with-authkey.authKeyFile = "/probe/authkey";
        sys = {
          pi-hole.with-password.passwordFile = "/probe/password";
          cloudflared = {
            tunnelID = "probe";
            credentialsFile = "/probe/tunnel.json";
          };
          grafana = {
            adminPasswordFile = "/probe/password";
            secretKeyFile = "/probe/key";
          };
          harmonia = {
            publicKey = "probe:key";
            signingKeyFile = "/probe/signing-key";
          };
        };
      };
      user = [
        den.aspects.dev.terminal.vix
        den.aspects.utilities.anki.web-sync
      ];
      userSettings.utilities.anki.web-sync.syncKeyFile = "/probe/key";
    };

    # Without impermanence, sops, btrfs snapshots and Tailscale. Its server would
    # be another host, so this only stands for one: see the check `restic`.
    restic-server = {
      host = [den.aspects.sys.restic.server];
      hostSettings.sys.restic.server = {
        listenAddress = "0.0.0.0";
        endpoint = "http://backup.example.org:8200/";
      };
    };

    # AnkiWeb, on a host without sops. The secret only has to look encrypted for the user's key.
    anki-web = {
      user = [
        den.aspects.security.sops
        den.aspects.utilities.anki.web-sync
      ];
      userEntry.sops.agePublicKey = "age1probe";
      userSettings = {
        security.sops.ageKeyFile = "key.txt";
        utilities.anki.web-sync.syncKey.sopsFile = builtins.toFile "anki-key.yaml" ''
          anki-key: probe
          sops: age1probe
        '';
      };
    };

    # Without the aspects they integrate with (docs/integrations.md), and with
    # `security.ssh` only on the user.
    without-integrations = {
      # A static address, but no SSH server.
      host = [den.aspects.core.hardware.static-ipv4];
      hostSettings.core.hardware.static-ipv4 = {
        interface = "eth0";
        address = "192.0.2.10";
        router = "192.0.2.1";
      };
      user = [
        den.aspects.extra.gaming.steam
        den.aspects.security.ssh.with-peers
        den.aspects.ui.bars.waybar
      ];
      userSettings.ui.bars.waybar.location = "London, UK";
    };

    neovim.user = [den.aspects.dev.editors.neovim];

    nixvim-plugins.user = [
      nixvim.plugins.competitest
      nixvim.plugins.easy-dotnet
      nixvim.plugins.luasnip
      nixvim.plugins.mini-files
      nixvim.plugins.undotree
    ];

    zen-examples.user = [
      zen-browser.full
      zen-browser.containers.example
      zen-browser.spaces.examples
    ];

    # Desktop shells pull niri in: their `niri` sub-aspects feed its collector.
    dms = {
      user = [
        niri.full
        dms._
        dms.bar._
        dms.plugins._
        dms.settings._
      ];
      userSettings = niriSettings;
    };

    noctalia = {
      user = [
        niri.full
        noctalia.full
        noctalia.bar._
      ];
      userSettings = niriSettings;
    };

    noctalia-shell = {
      user = [
        niri.full
        noctalia-shell._
        noctalia-shell.bar._
        noctalia-shell.plugins._
        noctalia-shell.settings._
      ];
      userSettings = niriSettings;
    };
  };

  # Turns on `niri.mirror`, which does nothing without an output.
  niriSettings.niri.mirror.targetOutput = "HDMI-A-1";

  # Aspects `aspect-coverage` leaves alone, with the reason.
  ignored = {
    wsl-host-aspect = "den's WSL battery; needs NixOS-WSL, which this flake doesn't use.";
  };

  # Minimal host the probed aspects are evaluated on. Defaults only, so
  # probed aspects (disko, impermanence) can define the root themselves.
  probeBase = {
    nixos = {
      fileSystems."/" =
        {
          device = "tmpfs";
          fsType = "tmpfs";
        }
        |> lib.mapAttrs (_: lib.mkDefault);
      boot.loader.grub.enable = false;
    };
  };

  # The probes with placeholder arguments: enough to read names and
  # `knownFailure` reasons, which never touch the arguments.
  probesOutline =
    lib.functionArgs probes
    |> lib.mapAttrs (arg: _: throw "probes: `${arg}` only exists inside a probe evaluation")
    |> probes;

  probeNames = lib.attrNames probesOutline;

  # Module adding a probe as host `probe-<name>`. `probeOf` gets den and the
  # namespaces from the module arguments in `config._module.args`.
  probeModule = name: probeOf: {config, ...}: let
    probe = probeOf config._module.args;
    host = "probe-${name}";
  in {
    den = lib.mkMerge [
      (probe.den or {})
      {
        hosts.${probe.system or probeSystem}.${host} = {
          # Some aspects link files from the repository checkout.
          repoRoot = "/probe";
          settings = lib.mkMerge [
            {basic.machine.type = lib.mkDefault "desktop";}
            (probe.hostSettings or {})
          ];
          users.probe =
            {
              isPrimaryUser = true;
              settings = probe.userSettings or {};
            }
            // probe.userEntry or {};
        };
        aspects.${host}.includes = [probeBase] ++ probe.host or [];
        aspects."probe@${host}".includes = probe.user or [];
      }
    ];
  };

  # One evaluation of the whole flake per probe. Hosts share flake outputs, so
  # in a single evaluation one broken probe would fail every other one too.
  evalProbe = name: probeOf:
    (inputs.flake-parts.lib.evalFlakeModule {inherit inputs;} {
      imports = [(inputs.import-tree ../.) (probeModule name probeOf)];
    })
    .config;

  probeHosts = lib.genAttrs probeNames (name: evalProbe name (args: (probes args).${name}));

  # Without its string context, using it doesn't build the probed system: only
  # the evaluation counts.
  probeDrvPath = name: probed:
    builtins.unsafeDiscardStringContext
    probed.flake.nixosConfigurations."probe-${name}".config.system.build.toplevel.drvPath;

  # Every aspect as the only one a host or user includes, for each kind of
  # entity it is meant for: `{host.<aspect> = <drvPath>; user.<aspect> = ...;}`.
  # Takes far too long for a check, so `just check-aspects` evaluates them.
  aspectsAlone = let
    inherit (config.amanako.lib) aspectPath checkEntityKinds;

    needs = import ./_aspects-alone.nix;
    aspectAt = den: path: lib.attrByPath (lib.splitString "/" path) {} (den.aspects // den.ful);

    # `found` and the aspects that `node` includes, directly or through others.
    withIncludes = found: node:
      node.includes or []
      |> lib.foldl' (found: include: let
        path = aspectPath include;
      in
        # Inline includes have no path. Groups (`._`) don't either, and what
        # is in them stays unknown: set `entityKinds` on aggregates of those.
        if path == null
        then withIncludes found (lib.optionalAttrs (builtins.isAttrs include) include)
        else if lib.elem path found
        then found
        else withIncludes (found ++ [path]) (aspectAt config.den path))
      found;

    # Whether none of the aspects is meant for another kind of entity only.
    fit = kind: aspects:
      (checkEntityKinds {
        entities = [
          {
            name = "probe";
            inherit kind;
            includes = aspects;
            receives = [];
          }
        ];
      }).misplaced
      == [];

    # An aggregate such as `zen-browser.full` has no content of its own, so what
    # it includes tells who it is for. If that contradicts itself, evaluate the
    # aspect anyway, to report it.
    kindsOf = aspect: let
      fitting = aspects: ["host" "user"] |> lib.filter (kind: fit kind aspects);
      kinds = fitting (withIncludes [aspect] (aspectAt config.den aspect));
    in
      if kinds == []
      then fitting [aspect]
      else kinds;

    probeOf = kind: aspect: args: let
      all = needs args;
      found =
        withIncludes [aspect] (aspectAt config.den aspect)
        |> map (path: all.${lib.replaceStrings ["/"] ["."] path} or {})
        # The other side only has settings for what a need includes there.
        |> map (need:
          removeAttrs need (
            lib.optional (kind != "host" && !(need ? host)) "hostSettings"
            ++ lib.optional (kind != "user" && !(need ? user)) "userSettings"
          ));
      merged = found |> lib.foldl' lib.recursiveUpdate {};
      listOf = key: found |> lib.concatMap (need: need.${key} or []);
    in
      merged
      // {
        host = listOf "host";
        user = listOf "user";
      }
      // {${kind} = listOf kind ++ [(aspectAt args.den aspect)];};
  in
    allAspects
    |> lib.subtractLists (lib.attrNames ignored)
    # Parts of another aspect are never included alone.
    |> lib.filter (aspect: !(aspectAt config.den aspect ? partOf))
    |> lib.concatMap (aspect: kindsOf aspect |> map (kind: {inherit aspect kind;}))
    |> lib.foldl' (result: {
      aspect,
      kind,
    }:
      lib.recursiveUpdate result {
        ${kind}.${aspect} = probeDrvPath "alone" (evalProbe "alone" (probeOf kind aspect));
      }) {
      host = {};
      user = {};
    };

  # Identities of every aspect resolved by any host or user of an evaluation.
  resolvedBy = hosts:
    hosts
    |> lib.concatMap (host: [host] ++ lib.attrValues host.users)
    |> lib.concatMap (entity: entity.aspects |> map (aspect: aspect.identity or ""));

  # Entity aspects (`den.aspects.<host>`) are the entities' own.
  entityNames = realHosts |> lib.concatMap (host: [host.name] ++ lib.attrNames host.users);

  # Identities (`group/name`) of the nodes in the aspect tree `aspects` that
  # match `predicate`. `provides` targets are not aspects.
  aspectsWhere = predicate: aspects: let
    structuralKeys = ["_" "provides" "meta" "includes" "excludes" "description" "name" "classes" "admits" "policyEnforcement"];
    isChild = node: key: value:
      builtins.isAttrs value
      && value ? meta
      && !(lib.hasPrefix "__" key)
      && !(lib.elem key (contentKeys ++ structuralKeys ++ node.__providesForwarded or []));
    walk = path: node:
      lib.optional (predicate node) (lib.concatStringsSep "/" path)
      ++ (node
        |> lib.filterAttrs (isChild node)
        |> lib.mapAttrsToList (key: walk (path ++ [key]))
        |> lib.concatLists);
  in
    aspects
    |> lib.mapAttrsToList (key: walk [key])
    |> lib.concatLists;

  contentKeys = lib.attrNames config.den.classes ++ lib.attrNames config.den.quirks ++ config.den.reservedKeys;

  # Every aspect with content of its own. Groups (e.g. `core`) have none.
  allAspects = removeAttrs config.den.aspects entityNames // config.den.ful |> aspectsWhere hasContent;

  hasContent = node:
    lib.any (key: node ? ${key}) contentKeys
    || (node.includes or []) != []
    # Content a user's aspect delivers to its host.
    || (node.provides or {}) ? to-hosts;

  # Aspects written as a function (`aspect = {user, ...}: {...}`). Their content
  # can't be read without calling them, so `allAspects` misses them.
  # Den keeps the function of a nested aspect among its `__contentValues`, and
  # turns that of a top-level one into an include marked `__ownBody`.
  parametricAspects =
    config.den.aspects
    // config.den.ful
    |> aspectsWhere (node:
      lib.any (definition: builtins.isFunction (definition.value or definition)) (node.__contentValues or [])
      || lib.any (include: include ? __ownBody) (node.includes or []));

  # Internal parts of an aspect (`partOf`) with settings of their own.
  partsWithSettings = let
    settingsKeys = config.amanako.entityKinds |> lib.attrValues |> lib.concatMap (kind: kind.settingsKeys);
  in
    config.den.aspects
    // config.den.ful
    |> aspectsWhere (node: node ? partOf && lib.any (key: node ? ${key}) settingsKeys);

  # Aspects of a namespace that don't include its `entry`, directly or through
  # another aspect. `entry` brings the options they set, so without it they fail
  # with "option does not exist" or do nothing.
  withoutEntry = let
    inherit (config.amanako.lib) aspectPath;

    reaches = target: seen: node:
      node.includes or []
      |> lib.any (include: let
        path = aspectPath include;
      in
        if path == null
        then builtins.isAttrs include && reaches target seen include
        else path == target || (!(lib.elem path seen) && reaches target (seen ++ [path]) include));
  in
    config.den.ful
    |> lib.filterAttrs (_: namespace: namespace ? entry)
    |> lib.mapAttrsToList (name: namespace:
      # `full` includes everything, and parts (`partOf`) have their own rule.
      {${name} = removeAttrs namespace ["entry" "full"];}
      |> aspectsWhere (node: hasContent node && !(node ? partOf) && !(reaches "${name}/entry" [] node)))
    |> lib.concatLists;

  # Aspects listing another one next to an include that visibly brings it, as
  # "<aspect>: <repeated>". Hosts and users get a warning instead, from
  # `basic.redundant-includes-checker`.
  redundantIncludes =
    allAspects
    |> lib.concatMap (aspect:
      config.amanako.lib.redundantIncludes {roots = [aspect];}
      |> map (report: "${aspect}: ${report.aspect}"));

  realHosts = config.den.hosts |> lib.attrValues |> lib.concatMap lib.attrValues;
in {
  perSystem = {
    pkgs,
    system,
    ...
  }: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests throws;

    probeEntities = probeHosts |> lib.mapAttrsToList (name: probed: probed.den.hosts.${probesOutline.${name}.system or probeSystem}."probe-${name}");

    covered = lib.genAttrs (resolvedBy realHosts ++ resolvedBy probeEntities ++ lib.attrNames ignored) (_: true);
  in {
    legacyPackages = {
      aspectsAlone = lib.optionalAttrs (system == probeSystem) aspectsAlone;

      # `{<name> = <drvPath>;}`, throwing for a probe that fails.
      probes = lib.optionalAttrs (system == probeSystem) (
        probeHosts
        |> lib.mapAttrs (name: probed: let
          drvPath = probeDrvPath name probed;
          knownFailure = probesOutline.${name}.knownFailure or null;
        in
          if knownFailure == null
          then drvPath
          else if throws drvPath
          then "fails as expected: ${knownFailure}"
          else throw "The probe `${name}` evaluates now, so remove its `knownFailure`.")
      );
    };

    # Only the value is conditional: flake-parts probes perSystem without a
    # valid `system` to decide whether `formatter` exists for every system, and
    # a top-level shape that depends on `system` makes that probe fail.
    checks = lib.optionalAttrs (system == probeSystem) {
      aspect-coverage = mkEvalTests "aspect-coverage" {
        # A new aspect nothing includes must get a probe or an `ignored` reason.
        testEveryAspectIsCovered = {
          expr = allAspects |> lib.filter (aspect: !(covered ? ${aspect}));
          expected = [];
        };

        # Take `host` or `user` in a class, quirk or settings instead: see
        # "Static aspects" in docs/design.md.
        testNoParametricAspects = {
          expr = lib.subtractLists (lib.attrNames ignored) parametricAspects;
          expected = [];
        };

        # Declare them on the aspect named by `partOf` instead: users never
        # include a part by name, so its path in `settings` is odd to them.
        testPartsHaveNoSettings = {
          expr = partsWithSettings;
          expected = [];
        };

        # Add `includes = [<namespace>.entry];` to them.
        testNamespaceAspectsIncludeEntry = {
          expr = withoutEntry;
          expected = [];
        };

        # Remove the repeated include: see "Naming subaspects" in docs/design.md.
        testNoRedundantIncludes = {
          expr = redundantIncludes;
          expected = [];
        };

        testIgnoredAspectsExist = {
          expr = ignored |> lib.attrNames |> lib.filter (aspect: !(lib.elem aspect allAspects));
          expected = [];
        };
      };
    };
  };
}
