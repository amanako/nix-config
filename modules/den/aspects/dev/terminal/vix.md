# Vix AI coding agent

`den.aspects.dev.terminal.vix` installs the `vix` CLI (from the `llm-agents`
flake input), persists `~/.vix` (hooks, jobs, config), and optionally runs the
`vixd` user daemon service.

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Wiring API keys with sops (`secrets.env`)](#wiring-api-keys-with-sops-secretsenv)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.dev.terminal.vix
];
```

| Setting | Default | Purpose |
|---|---|---|
| `runDaemonService` | `true` | Run `vixd` as a systemd user service (`After = ["graphical-session.target" "sops-nix.service"]`). |

```nix
# Disable the background daemon if you manage vixd manually:
settings.dev.terminal.vix.runDaemonService = false;
```

`vixd.service` sets `VIX_NO_MISSION_CONTROL=1` so it does not automatically open
the web UI on startup.

## Wiring API keys with sops (`secrets.env`)

`vixd.service` automatically attaches `EnvironmentFile = config.sops.templates."secrets.env".path`
when `config.sops.templates` contains `"secrets.env"`.

To provide an API key (for example `OPENROUTER_API_KEY`) without leaking it
into `/nix/store`:

1. Ensure `den.aspects.security.sops-user` is set up for the user (see
   [sops-secrets.md](../../../../../docs/sops-secrets.md)).
2. Create and encrypt the secret under `assets/users/<user>/secrets/`:

   ```bash
   cd assets
   nix shell nixpkgs#sops -c sops "users/<user>/secrets/openrouter-api-key.yaml"
   ```

   ```yaml
   openrouter-api-key: "<your-api-key>"
   ```

   Then `git add assets/users/<user>/secrets/openrouter-api-key.yaml`.

3. Declare the secret and `sops.templates."secrets.env"` in a user aspect `hm`
   block (see `modules/users/yasu/aspect/secrets.nix`):

   ```nix
   hm = {user, config, ...}: {
     sops.secrets.openrouter-api-key.sopsFile =
       user.settings.security.sops-user.secretsDir + "/openrouter-api-key.yaml";

     sops.templates."secrets.env" = {
       content = ''
         OPENROUTER_API_KEY="${config.sops.placeholder.openrouter-api-key}"
       '';
       mode = "0400";
     };
   };
   ```

4. Rebuild (`just rs`). `vixd.service` requires `sops-nix.service` so the
   template file is rendered before the daemon starts.

## Caveats

- **Disabling `runDaemonService` stops automatic env injection.** Without
  `vixd.service`, `secrets.env` is still decrypted to disk by `sops-nix`, but
  you must source it manually in your shell or configure provider keys in
  `~/.vix/`.
