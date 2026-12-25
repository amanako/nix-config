# Version control (`git` and `jujutsu`)

| Aspect | Purpose |
|---|---|
| `den.aspects.dev.tools.git` | Configures `programs.git` with user identity and commit signing (`signByDefault = true`). |
| `den.aspects.dev.tools.jujutsu` | Configures `programs.jujutsu`, inheriting `username` and `email` defaults from `git` when included, and persists `.config/jj/{repos,workspaces}`. |

`jujutsu` takes its name and email from `git`'s settings when both are included, so
set them once, under `settings.dev.tools.git`.

<!-- toc -->

- [Commit signing setup (GPG / SSH)](#commit-signing-setup-gpg--ssh)
- [Caveats](#caveats)

<!-- tocstop -->

## Commit signing setup (GPG / SSH)

1. For **GPG** signing, include `den.aspects.security.gpg` (enables `gpg` and
   `gpg-agent` with `pinentry-curses` and exports `GPG_TTY` in Nushell).
2. Generate or import your signing key, list the 16-character key ID:

   ```bash
   gpg --list-secret-keys --keyid-format=long
   ```

3. Copy the long key ID into `dev.tools.git.signingKey` (and
   `dev.tools.jujutsu.signing.key` with `backend = "gpg"`).
4. For **SSH** signing in Jujutsu, set `signing.backend = "ssh"` and pass your
   public key path or key string to `signing.key` (paired with
   `den.aspects.security.ssh` for `ssh-agent`).

## Caveats

- **`git` sets `signByDefault = true`.** If `signingKey` is `null`, Git asks GPG
  for a default key matching `user.email` or fails if none exists; set
  `signingKey` or override `programs.git.signing.signByDefault = false` if you do
  not sign commits.
