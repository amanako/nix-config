# Harmonia binary cache

[Harmonia] serves a host's `/nix/store` as a signed Nix binary cache. This is
useful for a small always-on machine (for example the Raspberry Pi) whose store
already contains closures you want other machines to reuse without uploading
them to a third-party cache.

| Aspect | Purpose |
|---|---|
| `den.aspects.sys.harmonia` | Runs the cache and signs narinfos with a sops-managed key. |
| `den.aspects.sys.tailscale-exposure.harmonia` | Exposes the cache over the tailnet via Tailscale Serve (includes `sys.harmonia`). |

<!-- toc -->

- [Enabling](#enabling)
- [Generating the signing key](#generating-the-signing-key)
- [Cache settings](#cache-settings)
- [Tailscale exposure](#tailscale-exposure)
- [Using the cache from clients](#using-the-cache-from-clients)
- [Garbage collection](#garbage-collection)
- [Verification](#verification)

<!-- tocstop -->

## Enabling

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.sys.tailscale-exposure.harmonia
];
```

`sys.harmonia` includes `security.sops-host`, so the host must already be able
to decrypt its secrets (see [sops-secrets.md](../../../../docs/sops-secrets.md)).

## Generating the signing key

Generate a key pair:

```bash
nix-store --generate-binary-cache-key <cache-name> \
  /tmp/harmonia-private.pem /tmp/harmonia-public.pem
```

- `<cache-name>` is an arbitrary identifier; use something recognizable such as
  the hostname.
- `harmonia-private.pem` contains the secret in the form
  `<cache-name>:<base64-secret>`.
- `harmonia-public.pem` contains the matching public key
  `<cache-name>:<base64-public>`.

Store the **private** key in the host's sops file
`assets/hosts/<host>/secrets/harmonia.yaml` under the key `key` (the aspect
declares `sops.secrets.harmonia-key` with `key = "key"`):

```bash
cd assets
nix shell nixpkgs#sops -c sops hosts/<host>/secrets/harmonia.yaml
```

```yaml
key: "<contents of harmonia-private.pem>"
```

Quote the value; it is a single line. Keep the **public** key — clients need it.
After the cache is running, delete the temporary private key:

```bash
rm /tmp/harmonia-private.pem
```

Losing the private key means clients can no longer trust newly signed paths;
back it up together with the other host secrets.

## Cache settings

| Setting | Default | Purpose |
|---|---|---|
| `sys.harmonia.endpoint` | `null` | Optional public base URL at which the cache is reachable (leave unset to derive from Tailscale Serve). |
| `sys.harmonia.port` | `5000` | Local listen port (bound on `[::]`). |
| `sys.harmonia.priority` | `5` | Substituter priority advertised in `nix-cache-info`; lower wins. |
| `sys.harmonia.message` | `null` | Optional `StoreDir` message in `/nix-cache-info`. |
| `sys.harmonia.gc.enable` | `true` | Run `harmonia-gc` automatically (nixpkgs channel hosts only). |
| `sys.harmonia.gc.ensureFree` | `null` | Free this much space (e.g. `"20G"` or `"20%"`). |
| `sys.harmonia.gc.deleteOlderThan` | `null` | Delete profile generations older than this (e.g. `"30d"`). |

The default priority `5` is lower than `cache.nixos.org` (`40`) and the
project's own cachix (`10`), so clients prefer this cache while still falling
through to the public caches on a miss.

The cache is not TLS-terminated by Harmonia itself. Integrity comes from the
narinfo signatures; transport is protected by Tailscale's WireGuard when the
cache is used over the tailnet.

## Tailscale exposure

`sys.tailscale-exposure.harmonia` uses a **raw TCP** forwarder:

```nix
# exposes the cache on the tailnet
includes = [
  den.aspects.sys.tailscale-exposure.harmonia
];
```

- Outward port: `8080` (TCP).
- Local target: `sys.harmonia.port` (`5000`).
- No TLS: Serve's TLS ports (`443`, `8443`, `10000`) are reserved for the other
  exposed services, so the substituter URL stays `http://`.

The cache is reachable only from the tailnet. The resulting URL is:

```text
http://<host>.<tailnet>.ts.net:8080
```

See [tailscale-exposure.md](../../../../docs/tailscale-exposure.md) for Serve/Funnel behavior and
port collisions.

## Using the cache from clients

Add the cache and its public key on each client. The public key is the content
of `harmonia-public.pem`:

```nix
nix.settings = {
  substituters = [
    "http://<host>.<tailnet>.ts.net:8080"
  ];

  trusted-public-keys = [
    "<cache-name>:<base64-public>"
  ];
};
```

For ad-hoc use:

```bash
nix build --store http://<host>.<tailnet>.ts.net:8080 nixpkgs#hello
```

`substituters` is consulted for normal builds; `trusted-public-keys` is what
lets the daemon accept the signed narinfos. If your flake also embeds the key in
`nixConfig.extra-trusted-public-keys`, both names refer to the same key material
but are used in different contexts.

## Garbage collection

Harmonia serves whatever is in the host's store. Because the cache can pull in
build-time dependencies that are no longer rooted, `sys.harmonia` optionally
runs `harmonia-gc`:

```nix
settings.sys.harmonia.gc = {
  enable = true;
  ensureFree = "20G";
  deleteOlderThan = "30d";
};
```

`harmonia-gc` only removes store paths without GC roots; it is independent of
`nix.gc`. The `gc` settings exist only when the host's `defaultChannel` is
`nixpkgs` (the option block is conditional), so do not set them on hosts using
another default channel.

## Verification

```bash
# Local cache info
curl -fsS http://127.0.0.1:5000/nix-cache-info

# Tailnet reachability
curl -fsS http://<host>.<tailnet>.ts.net:8080/nix-cache-info

# A signed narinfo (pick an existing store path hash)
curl -fsS http://<host>.<tailnet>.ts.net:8080/<hash>.narinfo
```

`nix-cache-info` should report `StoreDir: /nix/store` and the configured
priority. A narinfo should contain a `Sig:` line; if it does not, the signing
key was not loaded (check `systemctl status harmonia` and the sops secret).

[Harmonia]: https://github.com/nix-community/harmonia
