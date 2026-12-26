# First logins

What to do once in each service after including it, because the config can't do it. Do this
before making a service reachable for others: several start with a known password
or none at all.

| Service | Starts with | Do |
|---|---|---|
| [Your users](#your-users) | no password | set a hash before installing |
| [Calibre-Web](#calibre-web) | `admin` / `admin123` | change the password |
| [Syncthing](#syncthing) | no password | set one, allow other host names |
| [Pi-hole](#pi-hole) | no password | set one in the config |
| [Grafana](#grafana) | `admin` and the password from your secret | nothing |
| Anki sync server | accounts from your secrets | [move your collection](../modules/den/aspects/sys/anki-sync-server/anki-sync-server.md#moving-from-ankiweb) |
| Forgejo | no account | [create the admin](../modules/den/aspects/sys/forgejo/forgejo.md) |
| Tailscale | logged out | [log in, then approve the machine](tailscale.md#authentication) |

<!-- toc -->

- [Opening a web UI](#opening-a-web-ui)
- [Your users](#your-users)
- [Calibre-Web](#calibre-web)
- [Syncthing](#syncthing)
- [Pi-hole](#pi-hole)
- [Grafana](#grafana)

<!-- tocstop -->

## Opening a web UI

The services listen only on the host itself by default. Until you have done the steps below, reach
them through SSH:

```bash
ssh -L 9999:127.0.0.1:<port> <host>
```

Leave it running and open `http://127.0.0.1:9999` in your browser. `9999` can be any port that is free
on your own machine. The service's own port often isn't: with `sys.syncthing-client`, your
machine's Syncthing already uses `8384`.

## Your users

Users have no password until you give them one, so they can't log in at the console. With sops, use
`security.sops.user-passwords` (see [sops-secrets.md](sops-secrets.md#den-setup)).

On hosts with [impermanence](impermanence.md), a password set with `passwd` is gone after a
reboot, because `/etc/shadow` isn't kept. Change the hash in the config instead.

## Calibre-Web

Log in at port `8083` as `admin` with `admin123`, click your user name and set a new password.
Create further accounts under **Admin**.

If you forget it, set a new one on the host. `<package>` is what
`nix eval --raw .#nixosConfigurations.<host>.config.services.calibre-web.package` prints:

```bash
sudo systemctl stop calibre-web
sudo -u calibre-web <package>/bin/calibre-web \
  -p /var/lib/calibre-web/app.db -g /var/lib/calibre-web/gdrive.db -s 'admin:<new password>'
sudo systemctl start calibre-web
```

It rejects short or simple passwords.

## Syncthing

On the hub, through SSH at port `8384`:

1. **Actions → Settings → GUI**: set a user and a password. Without them, anyone reaching the page
   can share or overwrite any directory Syncthing can access.
2. **Actions → Advanced → GUI → Insecure Skip Host Check**: turn it on if you use
   `sys.tailscale-exposure.syncthing` or a reverse proxy. Syncthing otherwise answers
   `Host check error` to every name but `localhost`. The check protects web UIs without a
   password, so set the password first.

Then [pair your devices](../modules/den/aspects/sys/book-library.md#pairing-through-the-web-ui).

Both are kept in Syncthing's own state. Don't set only some of `services.syncthing.settings.gui` in
the config: NixOS replaces that whole section, so a password set here would be lost.

## Pi-hole

Without a password, anyone reaching the web UI sees every query of your network and can change what
is blocked. `pihole setpassword` doesn't work, as NixOS makes Pi-hole's settings read-only. Give the
password as a secret instead. With [sops](sops-secrets.md), create it:

```bash
just secret assets/hosts/<host>/secrets/pi-hole.yaml
```

```yaml
password: <password>
```

Then include `den.aspects.security.pi-hole.with-password` on the host and rebuild.

Without sops, set `settings.security.pi-hole.with-password.passwordFile` to a file on the host that contains only the password. After
changing that file, restart `pihole-ftl` yourself.

## Grafana

Log in as `admin` with the `password` from
[your secret](../modules/den/aspects/sys/monitoring.md#creating-the-secrets).

The secret only counts on the very first start. Afterwards, changing it has no effect: change
the password in Grafana under your profile. If you forget it, set a new one on the host, with
`<package>` from `nix eval --raw .#nixosConfigurations.<host>.config.services.grafana.package`:

```bash
sudo -u grafana <package>/bin/grafana cli --homepath /var/lib/grafana \
  admin reset-admin-password '<new password>'
```
