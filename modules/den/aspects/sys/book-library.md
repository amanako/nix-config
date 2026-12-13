# Shared book library

The book stack keeps one root directory on the server and shares it in two
directions:

- **Calibre-Web** serves the indexed Calibre library to browsers.
- **Syncthing** syncs the same directory to user devices.

| Aspect | Scope | Purpose |
|---|---|---|
| `den.aspects.sys.book-library` | host | The shared root, the `books` group, and persistence. |
| `den.aspects.sys.calibre-web` | host | Calibre-Web on top of the shared root. |
| `den.aspects.sys.syncthing.book-serve` | host | Always-on Syncthing hub for the shared root. |
| `den.aspects.sys.syncthing-client` | user | Per-user Syncthing client with a persisted sync path. |
| `den.aspects.sys.tailscale-exposure.calibre-web` | host | Serves Calibre-Web over the tailnet. |
| `den.aspects.sys.tailscale-exposure.syncthing` | host | Serves the Syncthing web UI over the tailnet. |

<!-- toc -->

- [The shared root](#the-shared-root)
- [Calibre-Web](#calibre-web)
- [Syncthing hub](#syncthing-hub)
- [Syncthing clients](#syncthing-clients)
- [Pairing through the web UI](#pairing-through-the-web-ui)
- [Tailscale exposures](#tailscale-exposures)
- [Example](#example)
- [Caveats](#caveats)

<!-- tocstop -->

## The shared root

`sys.book-library` declares a directory and a shared group:

```nix
settings.sys.book-library.path = "/srv/library";
```

The aspect:

- creates the directory with `root:books` and mode `2770` (setgid, group
  writable), so both service users can write;
- persists the whole directory through `persistHost`;
- creates the `books` group used by Calibre-Web and Syncthing.

The Calibre database lives at `<path>/calibre`. The library root itself stays
free for loose documents that are synced but not indexed by Calibre.

## Calibre-Web

```nix
includes = [
  den.aspects.sys.calibre-web
];

settings.sys.calibre-web = {
  listenPort = 8083;      # default
  enableUploads = true;   # default
};
```

`sys.calibre-web` includes `sys.book-library`, listens on `127.0.0.1:8083`,
uses `<path>/calibre` as its Calibre library, and adds the `calibre-web` user to
the `books` group. A oneshot service creates an empty `metadata.db` on first
boot, because Calibre-Web refuses to start without one. Its own
`/var/lib/calibre-web` state is persisted automatically.

Do not open the Calibre-Web port directly; expose it through Tailscale Serve
(below) or another reverse proxy.

## Syncthing hub

```nix
includes = [
  den.aspects.sys.syncthing.book-serve
];
```

The hub enables the system Syncthing service, opens its default ports, persists
`/var/lib/syncthing`, and adds the `syncthing` user to `books`. It deliberately
sets:

```nix
overrideDevices = false;
overrideFolders = false;
```

Pairing and folder sharing are therefore done through the web UI and survive
restarts. Declaring devices or folders in Nix would reset the manually shared
devices on every activation.

## Syncthing clients

The client is a **user** aspect:

```nix
includes = [
  den.aspects.sys.syncthing-client
];

settings.sys.syncthing-client.syncPath = "Books"; # default
```

`syncPath` is relative to the home directory and is where the shared library
should land (`~/Books` by default). The aspect enables the Home Manager
Syncthing service and persists:

- `.local/state/syncthing`
- `.config/syncthing`
- the `syncPath` directory

Use the same path when accepting the folder in the Syncthing web UI. On an
impermanent host, a path outside the persisted set disappears at reboot.

## Pairing through the web UI

On the hub:

1. Reach the Syncthing web UI locally (`http://127.0.0.1:8384` over SSH) or via
   the Tailscale Serve URL.
2. Add the client's device ID.
3. Share the library folder. The folder path must be
   `settings.sys.book-library.path` (for example `/srv/library`).

On the client:

1. Open its Syncthing web UI.
2. Accept the shared folder.
3. Set the folder path to the configured `syncPath` (`~/Books` by default).

Both sides must use the same folder ID; it is created by the hub when the
folder is first shared. Because `overrideDevices`/`overrideFolders` are off, the
pairing is stored in Syncthing's own config and is not regenerated on rebuild.

## Tailscale exposures

```nix
includes = [
  den.aspects.sys.tailscale-exposure.calibre-web
  den.aspects.sys.tailscale-exposure.syncthing
];
```

| Exposure | Outward port | Local target |
|---|---|---|
| `calibre-web` | `8444` | `settings.sys.calibre-web.listenPort` (`8083`) |
| `syncthing` | `8445` | `settings.sys.tailscale-exposure.syncthing.listenPort` (`8384`) |

The Syncthing exposure's `listenPort` is only the local target. Keep it equal to
Syncthing's actual GUI address (the default `8384`); if you change it, also set
`services.syncthing.settings.guiAddress` on the host. Both exposures set
`openFirewall = true` and forward over Tailscale Serve. See
[tailscale-exposure.md](../../../../docs/tailscale-exposure.md).

## Example

Server:

```nix
includes = [
  den.aspects.sys.calibre-web
  den.aspects.sys.tailscale-exposure.calibre-web
  den.aspects.sys.tailscale-exposure.syncthing
];

settings.sys.book-library.path = "/srv/library";
```

Client:

```nix
includes = [
  den.aspects.sys.syncthing-client
];

settings.sys.syncthing-client.syncPath = "Books";
```

## Caveats

- **One writer for the Calibre database.** Calibre-Web on the server owns
  `<path>/calibre/metadata.db`. Do not point a desktop Calibre at the same
  synced directory while the server is using it; database files are not safe to
  edit from two machines at once.
- **The hub must be reachable.** The client syncs only while the hub is online;
  `openDefaultPorts` and the Tailscale exposure make that possible without
  manual port forwarding.
- **Changing `path` moves the library.** The tmpfiles rule creates the new
  directory but does not migrate data.
- **The `books` group is the access-control boundary.** Any user added to it can
  write the library; keep the mode at `2770` unless you deliberately want to
  tighten it.
