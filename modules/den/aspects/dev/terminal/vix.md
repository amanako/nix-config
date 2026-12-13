# Vix AI coding agent

`den.aspects.dev.terminal.vix` installs the `vix` CLI (from the `llm-agents`
flake input), persists `~/.vix` (hooks, jobs, config), and optionally runs the
`vixd` user daemon service.

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Provider API keys](#provider-api-keys)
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
| `runDaemonService` | `true` | Run `vixd` as a systemd user service (`After = ["graphical-session.target"]`). |

```nix
# Disable the background daemon if you manage vixd manually:
settings.dev.terminal.vix.runDaemonService = false;
```

`vixd.service` sets `VIX_NO_MISSION_CONTROL=1` so it does not automatically open
the web UI on startup.

## Provider API keys

Either configure them in `~/.vix/`, or keep them in sops and hand them to the
daemon as environment variables. For the latter:

1. Set up `den.aspects.security.sops` for the user (see
   [sops-secrets.md](../../../../../docs/sops-secrets.md)).
2. Name the variable and the service in one of the user's aspects:

   ```nix
   den.aspects.<user>.userSecretEnv.OPENROUTER_API_KEY.services = ["vixd"];
   ```

3. Create the secret from the repository root. The file and its key are named
   after the variable:

   ```bash
   just secret assets/users/<user>/secrets/openrouter-api-key.yaml
   ```

   ```yaml
   openrouter-api-key: "<your-api-key>"
   ```

4. Rebuild (`just rs`). `vixd` then starts once the secret is decrypted.

## Caveats

- **`runDaemonService = false` leaves nothing to pass the keys to.** Leave
  `services` out of `userSecretEnv` in that case, or the build fails, and `source`
  `config.sops.templates."secrets.env".path` in the shell you start `vixd` from.
