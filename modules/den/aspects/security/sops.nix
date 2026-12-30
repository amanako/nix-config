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

  recipients =
    den.hosts
    |> lib.attrValues
    |> lib.concatMap lib.attrValues
    |> amanako.lib.sopsRecipients;

  # Added to sops-nix's own options for a secret.
  describedSecrets = {
    options.sops.secrets = mkOption {
      type = types.attrsOf (types.submodule {
        options.description = mkOption {
          type = types.str;
          default = "";
          example = "Password of Grafana's admin user.";
          description = "What the secret is. `just secret` shows it when creating the secret.";
        };
      });
    };
  };
in {
  flake-file.inputs.sops-nix.url = "github:Mic92/sops-nix";

  den.aspects.security.sops = {
    description = ''
      Sops-nix secret management: a host including it decrypts machine secrets,
      a user including it their own secrets. Include it on each entity with
      secrets of its own.
    '';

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
          Either set this or ${host.name}.settings.security.sops.ageKeyFile, but not both as it's unnecessary.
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
          Either set this or ${host.name}.settings.security.sops.sshKeyPaths, but not both as it's unnecessary.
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
      # `sopsFile = host.settings.security.sops.secretsDir + "/name.yaml"`.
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

    userSettings = {user, ...}: {
      ageKeyFile = mkOption {
        type = types.str;
        example = ".config/sops/age/keys.txt";
        description = ''
          Age key file the user decrypts secrets with, relative to user's home directory.
          Should be specified WITHOUT persist mounpoint.
          Must be set explicitly; there is no default.
        '';
      };

      defaultSopsFile = mkOption {
        type = types.nullOr types.path;
        default = null;
        example = "${user.repoRoot}/assets/users/${user.userName}/secrets/default.yaml";
        description = ''
          Default sops file for the user's secrets. With host/user-scoped secret
          directories there is no single default, so set this per user or pass
          `sopsFile` on each secret.
        '';
      };

      # Store-imported directory of this user's encrypted secrets. The path is
      # relative to this aspect module so Nix copies the files into the store
      # (sops-install-secrets reads them inside a pure-eval sandbox, where an
      # absolute `repoRoot` path is invisible). Reference a secret with
      # `sopsFile = user.settings.security.sops.secretsDir + "/name.yaml"`.
      secretsDir = mkOption {
        type = types.path;
        default = ../../../../assets/users/${user.userName}/secrets;
        description = ''
          Directory of this user's encrypted secret files, imported into the Nix
          store. Convenience tool. Use it to set `sopsFile` on user secrets without hardcoding a
          relative path in every declaration.
        '';
      };
    };

    # Quirks are also read for a user including sops on a host without it.
    persistHost = {host, ...}: let
      cfg = host.settings.security.sops;
    in
      lib.optionalAttrs (amanako.lib.includesAspect {inherit host;} den.aspects.security.sops) {
        files =
          (cfg.sshKeyPaths |> map toString)
          ++ lib.optionals (cfg.ageKeyFile != null) [
            cfg.ageKeyFile
          ];
      };

    persistUser = {user, ...}: {
      files = [
        user.settings.security.sops.ageKeyFile
      ];
    };

    # A host must be able to decrypt its secrets: either via SSH host keys or a
    # dedicated age key file. Fail fast here, since a silent decryption failure
    # at activation (secrets simply not mounting) is hard to debug.
    hostConflicts.assertions = [
      ({host, ...}: let
        cfg = host.settings.security.sops;
      in
        lib.optionals (amanako.lib.includesAspect {inherit host;} den.aspects.security.sops) [
          {
            subject = [
              "security.sops"
            ];
            target = [
              "sops-nix"
            ];
            assertion =
              cfg.sshKeyPaths != [] || cfg.ageKeyFile != null;
            message = ''
              security.sops: set either `${host.name}.settings.security.sops.sshKeyPaths`
              or `${host.name}.settings.security.sops.ageKeyFile` so the host can decrypt its secrets.
            '';
          }
        ])
    ];

    nixos = {
      host,
      config,
      ...
    }: let
      cfg = host.settings.security.sops;

      # Prefix the path for ephemeral hosts where necessary
      persistenceDir =
        lib.optionalString (amanako.lib.includesAspect {inherit host;} den.aspects.core.impermanence)
        host.settings.core.impermanence.persistenceDir;
    in {
      imports = [
        inputs.sops-nix.nixosModules.sops
        describedSecrets
      ];

      assertions = amanako.lib.sopsAssertions {
        recipients = recipients.host host;
        everyone = recipients.all;
        entity = "host ${host.name}";
        inherit (cfg) publicKey;
        publicKeyOption = "den.hosts.${host.system}.${host.name}.settings.security.sops.publicKey";
        publicKeyCommand =
          if cfg.ageKeyFile != null
          then "sudo nix shell nixpkgs#age -c age-keygen -y ${cfg.ageKeyFile}"
          else "nix run nixpkgs#ssh-to-age -- -i ${cfg.sshKeyPaths |> lib.take 1 |> lib.concatMapStrings toString}.pub";
        inherit (config.sops) secrets;
      };

      sops = {
        # Secrets are encrypted with age; no RSA host key is imported for GPG.
        gnupg.sshKeyPaths = [];

        age = {
          sshKeyPaths =
            mkIf
            (cfg.sshKeyPaths != [])
            (cfg.sshKeyPaths |> map (path: "${persistenceDir}${toString path}"));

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

    hm = {
      host,
      user,
      config,
      ...
    }: let
      cfg = user.settings.security.sops;

      absolutePath = config.home.homeDirectory + "/" + cfg.ageKeyFile;

      # Prefix the path for ephemeral hosts where host doesn't have /home as persistent.
      # Marked as mountHomeDir = false.
      persistenceDir =
        lib.optionalString
        (amanako.lib.includesAspect {inherit host;} den.aspects.core.impermanence
          && !host.settings.core.impermanence.mountHomeDir)
        host.settings.core.impermanence.persistenceDir;
    in {
      imports = [
        inputs.sops-nix.homeManagerModules.sops
        describedSecrets
      ];

      assertions = amanako.lib.sopsAssertions {
        recipients = recipients.user user.userName;
        everyone = recipients.all;
        entity = "user ${user.userName}";
        publicKey = user.sops.agePublicKey;
        publicKeyOption = "den.hosts.<system>.<host>.users.${user.userName}.sops.agePublicKey";
        publicKeyCommand = "nix shell nixpkgs#age -c age-keygen -y ~/${cfg.ageKeyFile}";
        inherit (config.sops) secrets;
      };

      # Export a variable to be able to decrypt files when changing/re-crypting passwords
      home.sessionVariables."SOPS_AGE_KEY_FILE" = absolutePath;

      sops = {
        # Since path is relative to home directory append one / for full path.
        # On ephemeral hosts prefix with the persistent mount so the key survives reboots.
        age.keyFile = persistenceDir + absolutePath;
        defaultSopsFile = mkIf (cfg.defaultSopsFile != null) cfg.defaultSopsFile;
      };
    };
  };
}
