# Harmonia binary cache

[Harmonia] serves a host's `/nix/store` as a signed Nix binary cache. This is
useful for an always-on machine whose store
already contains closures you want other machines to reuse without uploading
them to a third-party cache.

| Aspect | Purpose |
|---|---|
| `den.aspects.sys.harmonia` | Runs the cache and signs narinfos with your key. |
| `den.aspects.sys.tailscale-exposure.harmonia` | Optional: exposes the cache over the tailnet (includes `sys.harmonia`). |
| `den.aspects.core.nix.fleet-caches` | Makes a host substitute from the caches other hosts serve. |

<!-- toc -->

- [Enabling](#enabling)
- [Generating the signing key](#generating-the-signing-key)
- [Cache settings](#cache-settings)
- [Making it reachable](#making-it-reachable)
- [Using the cache from clients](#using-the-cache-from-clients)
- [Garbage collection](#garbage-collection)
- [Verification](#verification)

<!-- tocstop -->

## Enabling

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.sys.harmonia
];
```

Then set the signing key and make the cache reachable, both below.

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

Set the **public** key in the host's entry; the clients in this flake read it from
there:

```nix
settings.sys.harmonia.publicKey = "<contents of harmonia-public.pem>";
```

If you only have the private key left, `nix key convert-secret-to-public < <file>`
prints the public one.

The **private** key goes into the host's secrets. With `security.sops` on the host
(see [sops-secrets.md](../../../../docs/sops-secrets.md)):

```bash
just secret assets/hosts/<host>/secrets/harmonia.yaml
```

```yaml
key: "<contents of harmonia-private.pem>"
```

Without sops, put the file on the host yourself and name it in
`settings.sys.harmonia.signingKeyFile`. After the cache is running, delete the
temporary files:

```bash
rm /tmp/harmonia-private.pem /tmp/harmonia-public.pem
```

If you lose the private key, generate a new pair, set the new `publicKey` and
rebuild the clients.

## Cache settings

| Setting | Default | Purpose |
|---|---|---|
| `sys.harmonia.publicKey` | *(required)* | Public half of the signing key. |
| `sys.harmonia.endpoint` | `null` | Base URL at which other hosts reach the cache (see below). |
| `sys.harmonia.listenAddress` | `"127.0.0.1"` | Address to listen on. Any other than loopback also opens the port in the firewall. |
| `sys.harmonia.listenPort` | `5000` | Port to listen on. |
| `sys.harmonia.priority` | `5` | Substituter priority advertised in `nix-cache-info`; lower wins. |
| `sys.harmonia.message` | `null` | Optional `StoreDir` message in `/nix-cache-info`. |
| `sys.harmonia.gc.enable` | `true` | Run `harmonia-gc` automatically (nixpkgs channel hosts only). |
| `sys.harmonia.gc.ensureFree` | `null` | Free this much space (e.g. `"20G"` or `"20%"`). |
| `sys.harmonia.gc.deleteOlderThan` | `null` | Delete profile generations older than this (e.g. `"30d"`). |

The default priority `5` is lower than `cache.nixos.org` (`40`) and the
project's own cachix (`10`), so clients prefer this cache while still falling
through to the public caches on a miss.

Harmonia itself serves plain HTTP. Integrity comes from the narinfo signatures;
HTTPS or a VPN would only add privacy.

## Making it reachable

By default the cache only listens on the host itself, and no client uses it. Pick
one:

- **On the LAN:** listen on the network and tell clients the URL:

  ```nix
  settings.sys.harmonia = {
    listenAddress = "0.0.0.0";
    endpoint = "http://192.0.2.10:5000";
  };
  ```

- **Under your own domain:** point a reverse proxy at `127.0.0.1:5000` and set
  `endpoint = "https://cache.example.org"`.
- **Over the tailnet:** include `den.aspects.sys.tailscale-exposure.harmonia`
  instead of `sys.harmonia`. It forwards raw TCP on port `8080`, and clients use
  `http://<host>:8080` (a MagicDNS name) without further settings. See
  [tailscale-exposure.md](../../../../docs/tailscale-exposure.md).

## Using the cache from clients

Hosts in this flake need `den.aspects.core.nix.fleet-caches`, which
`core.nix.common` already includes. It adds every other host's cache with its key.

Machines outside the flake need the URL and the public key in their Nix settings:

```nix
nix.settings = {
  extra-substituters = ["http://<host>:8080"];
  extra-trusted-public-keys = ["<public key>"];
};
```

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

# From a client, at the URL it uses
curl -fsS <url>/nix-cache-info

# A signed narinfo (pick an existing store path hash)
curl -fsS <url>/<hash>.narinfo
```

`nix-cache-info` should report `StoreDir: /nix/store` and the configured
priority. A narinfo should contain a `Sig:` line; if it does not, the signing
key was not loaded (check `systemctl status harmonia` and the secret).

[Harmonia]: https://github.com/nix-community/harmonia
