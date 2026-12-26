# Anki sync server

Runs Anki's own sync server on one host, for the users in the fleet who want it instead of
AnkiWeb. Anki syncs with one server at a time, so each user picks one of:

| Aspect on the user | Syncs with |
|---|---|
| `utilities.anki.sync-sops` | AnkiWeb ([setup](../../utilities/anki/key-file-setup.md)) |
| `utilities.anki.fleet-sync` | this server, or another one in the fleet |

<!-- toc -->

- [Setting it up](#setting-it-up)
- [Moving from AnkiWeb](#moving-from-ankiweb)
- [Phones and other devices](#phones-and-other-devices)
- [Going back to AnkiWeb](#going-back-to-ankiweb)
- [The secrets](#the-secrets)
  * [Without sops](#without-sops)

<!-- tocstop -->

## Setting it up

1. Include `den.aspects.sys.anki-sync-server` on the host. It listens on the host itself only, so make it
   reachable:
   - with an exposure, which tells users its URL by itself. For Tailscale that is
     `den.aspects.sys.tailscale-exposure.anki-sync-server` ([more](../../../../../docs/tailscale-exposure.md)), or
   - in any other way, such as a reverse proxy, setting `settings.sys.anki-sync-server.endpoint` to the URL.
     Use HTTPS, as the login is sent to it.
2. Include `den.aspects.utilities.anki.fleet-sync` on the user and set
   `settings.utilities.anki.fleet-sync.server` to that host's name. The user can be on any host: Anki gets the
   server's URL, and the server an account for the user.
3. With `security.sops` on both the user and the server, create the account's secrets (otherwise see
   [below](#without-sops)):

   ```bash
   just anki-sync-secret <user>@<host>
   ```

4. Rebuild the server first, then the user's host.

## Moving from AnkiWeb

AnkiWeb keeps its copy, but no longer receives anything new.

1. Sync every device with AnkiWeb one last time, and keep a backup: **File → Export**, as an *Anki
   Collection Package* including media.
2. Rebuild as above and start Anki. The server is empty, so the first sync uploads your whole collection.
3. The media follows. If Anki says "Please sync again", do so: it took the media for already uploaded,
   because it was on AnkiWeb, noticed that the server has none, and sends all of it the second time.

The server accepts uploads of up to 100 MB (compressed) and 300 MB unpacked, media not counted. For a larger collection, raise
`systemd.services.anki-sync-server.environment.MAX_SYNC_PAYLOAD_MEGS` on the host.

## Phones and other devices

The device must be able to reach the server's URL, for example by being on the same tailnet. Set that URL as
the custom sync server. This prints it:

```bash
nix eval --raw .#nixosConfigurations.<host>.config.home-manager.users.<user>.programs.anki.profiles.<profile>.sync.url
```

Log in with your user name and the password, which this prints:

```bash
nix run nixpkgs#sops -- decrypt assets/users/<user>/secrets/anki-fleet-sync.yaml
```

Choose to download on the first sync.

## Going back to AnkiWeb

Include `utilities.anki.sync-sops` again instead. Anki then asks for a full sync: choose **upload**, as
AnkiWeb has the older copy. Sync once more if it says "Please sync again".

## The secrets

The server needs the password itself, while Anki on the desktop needs the key made from it, the SHA-1 of
`<user>:<password>`. `just anki-sync-secret` generates one password and writes both:

| Default file | Contents | Setting |
|---|---|---|
| `assets/hosts/<server>/secrets/anki-sync/<user>.yaml` | `password` | `sys.anki-sync-server.passwordsDir` on the server |
| `assets/users/<user>/secrets/anki-fleet-sync.yaml` | `key`, and `password` for other devices | `utilities.anki.fleet-sync.syncKey` on the user |

It reads the locations from these settings. New files need only public keys. If the user's file already
exists, it adds to it, which takes the user's private key, and it never replaces a password.

To change a password, delete both files (or just the two keys, in a shared file), run it again and
rebuild both hosts. Then log in again on other devices.

### Without sops

Either side can take a file you put there yourself instead:

| Side | Setting | The file holds |
|---|---|---|
| Server | `sys.anki-sync-server.passwordFiles.<user>` | the password |
| User | `utilities.anki.fleet-sync.syncKeyFile` | the key |

Anki only takes the key, not the password. This asks for the password and prints the key:

```bash
read -rs password; printf '%s' "<user>:$password" | sha1sum | cut -d' ' -f1
```
