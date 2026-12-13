# Version control (`git` and `jujutsu`)

| Aspect | Purpose |
|---|---|
| `den.aspects.dev.tools.git` | Configures `programs.git` with user identity and commit signing (`signByDefault = true`). |
| `den.aspects.dev.tools.jujutsu` | Configures `programs.jujutsu`, inheriting `username` and `email` defaults from `git` when included, and persists `.config/jj/{repos,workspaces}`. |

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
  * [Git](#git)
  * [Jujutsu](#jujutsu)
- [Commit signing setup (GPG / SSH)](#commit-signing-setup-gpg--ssh)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.dev.tools.git
  den.aspects.dev.tools.jujutsu
];
```

### Git

`user.settings.dev.tools.git`:

| Setting | Default | Purpose |
|---|---|---|
| `username` | `""` | Passed to `programs.git.settings.user.name`. |
| `email` | `""` | Passed to `programs.git.settings.user.email`. |
| `signingKey` | `null` | 16-character alphanumeric key ID (`programs.git.signing.key`). |

### Jujutsu

`user.settings.dev.tools.jujutsu`:

| Setting | Default | Purpose |
|---|---|---|
| `username` | `git.username` (or `""`) | Passed to `programs.jujutsu.settings.user.name`. |
| `email` | `git.email` (or `""`) | Passed to `programs.jujutsu.settings.user.email`. |
| `signing.backend` | `"none"` | Signing backend (`"none"`, `"gpg"`, or `"ssh"`). |
| `signing.key` | `""` | Key ID or public key used to sign commits (`behavior = "own"`). |

```nix
# modules/users/<user>/entry/<user>.nix
settings.dev.tools = {
  git = {
    username = "alice";
    email = "alice@example.com";
    signingKey = "A1B2C3D4E5F6G7H8";
  };

  jujutsu.signing = {
    backend = "gpg";
    key = "A1B2C3D4E5F6G7H8";
  };
};
```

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
- **Keep `git` and `jujutsu` emails consistent** if you co-locate `.jj` and
  `.git` repositories (`jujutsu` inherits `git.username` and `git.email`
  automatically when `dev.tools.git` is included).
