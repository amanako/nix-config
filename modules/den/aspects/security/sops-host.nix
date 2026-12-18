{
  amanako,
  den,
  lib,
  inputs,
  ...
}: let
  inherit
    (lib)
    mkIf
    mkOption
    types
    ;
in {
  flake-file.inputs.sops-nix.url = "github:Mic92/sops-nix";

  den.aspects.security.sops-host = {
    description = "Sops-nix secret management for machine secrets.";

    hostSettings = {host, ...}: {
      publicKey = mkOption {
        type = types.nullOr (types.strMatching "age1[0-9a-z]+");
        default = null;
        example = "age1ctptalgwuhp7cw2q0p5cr9lfnhqs8gxa96swn4laae3djzrja5zqysdpcg";
        description = ''
          Age public key this host's secrets are encrypted for (see
          `.sops.yaml`). Required: evaluation fails with the command that
          prints it.
        '';
      };

      sshKeyPaths = mkOption {
        type = lib.types.listOf lib.types.path;
        default = [];
        example = [
          "/etc/ssh/ssh_host_ed25519_key"
        ];
        description = ''
          Path to ssh host private keys sops-nix derives age recipients from for decryption.
          Should be specified WITHOUT persist mounpoint.
          Must be persisted across reboots for ephemeral systems, otherwise
          the host can no longer decrypt its own secrets after a reboot.
          Either set this or ${host.name}.settings.security.sops-host.ageKeyFile, but not both as it's unnecessary.
        '';
      };

      ageKeyFile = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "/etc/sops/key.txt";
        description = ''
          Optional dedicated age key file used for decryption instead of deriving it
          from SSH host keys. Must be persisted across reboots for ephemeral setups.
          Should be specified WITHOUT persist mounpoint.
          Either set this or ${host.name}.settings.security.sops-host.sshKeyPaths, but not both as it's unnecessary.
        '';
      };

      defaultSopsFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        example = /. + "${host.repoRoot}/assets/hosts/${host.name}/secrets/default.yaml";
        description = ''
          Default sops file used for every secret that does not set `sopsFile`
          explicitly. With host/user-scoped secret directories there is no single
          default, so set this per host or pass `sopsFile` on each secret.
        '';
      };

      # Store-imported directory of this host's encrypted secrets. The path is
      # relative to this aspect module so Nix copies the files into the store
      # (sops-install-secrets reads them inside a pure-eval sandbox, where an
      # absolute `repoRoot` path is invisible). Reference a secret with
      # `sopsFile = host.settings.security.sops-host.secretsDir + "/name.yaml"`.
      secretsDir = mkOption {
        type = types.path;
        default = ../../../../assets/hosts/${host.name}/secrets;
        description = ''
          Directory of this host's encrypted secret files, imported into the Nix
          store. Convenience tool. Use it to set `sopsFile` on host secrets without hardcoding a
          relative path in every declaration.
        '';
      };
    };

    persistHost = {host, ...}: let
      cfg = host.settings.security.sops-host;
    in {
      files =
        map toString cfg.sshKeyPaths
        ++ lib.optionals (cfg.ageKeyFile != null) [
          cfg.ageKeyFile
        ];
    };

    # A host must be able to decrypt its secrets: either via SSH host keys or a
    # dedicated age key file. Fail fast here, since a silent decryption failure
    # at activation (secrets simply not mounting) is hard to debug.
    hostConflicts.assertions = [
      ({host, ...}: let
        cfg = host.settings.security.sops-host;
      in [
        {
          subject = [
            "security.sops-host"
          ];
          target = [
            "sops-nix"
          ];
          assertion =
            cfg.sshKeyPaths != [] || cfg.ageKeyFile != null;
          message = ''
            security.sops-host: set either `${host.name}.settings.security.sops-host.sshKeyPaths`
            or `${host.name}.settings.security.sops-host.ageKeyFile` so the host can decrypt its secrets.
          '';
        }
      ])
    ];

    nixos = {
      host,
      config,
      ...
    }: let
      cfg = host.settings.security.sops-host;
      recipients =
        den.hosts
        |> lib.attrValues
        |> lib.concatMap lib.attrValues
        |> amanako.lib.sopsRecipients;

      # Prefix the path for ephemeral hosts where necessary
      persistenceDir =
        den.aspects.core.impermanence
        |> host.hasAspect
        |> lib.flip lib.optionalString host.settings.core.impermanence.persistenceDir;
    in {
      imports = [
        inputs.sops-nix.nixosModules.sops
      ];

      assertions = amanako.lib.sopsAssertions {
        recipients = recipients.host host;
        everyone = recipients.all;
        entity = "host ${host.name}";
        inherit (cfg) publicKey;
        publicKeyOption = "den.hosts.${host.system}.${host.name}.settings.security.sops-host.publicKey";
        publicKeyCommand =
          if cfg.ageKeyFile != null
          then "sudo nix shell nixpkgs#age -c age-keygen -y ${cfg.ageKeyFile}"
          else "nix run nixpkgs#ssh-to-age -- -i ${lib.concatMapStrings toString (lib.take 1 cfg.sshKeyPaths)}.pub";
        inherit (config.sops) secrets;
      };

      sops = {
        # Secrets are encrypted with age; no RSA host key is imported for GPG.
        gnupg.sshKeyPaths = [];

        age = {
          sshKeyPaths =
            mkIf
            (cfg.sshKeyPaths != [])
            (map (path: "${persistenceDir}${toString path}") cfg.sshKeyPaths);

          keyFile =
            mkIf
            (cfg.ageKeyFile != null)
            "${persistenceDir}${cfg.ageKeyFile}";
        };

        defaultSopsFile =
          mkIf
          (cfg.defaultSopsFile != null)
          cfg.defaultSopsFile;
      };
    };
  };
}
