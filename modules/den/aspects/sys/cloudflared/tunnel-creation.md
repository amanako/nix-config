# Tunnel creation with cloudflared

This documents explains using `cloudflared` utility to create tunnels, creating a secret with sops, and wiring in the tunnel to NixOS configuration.
If new to sops, check out [sops doc](../../../../../docs/sops-secrets.md) beforehand.

<!-- toc -->

- [General info](#general-info)
- [Tunnel secret creation](#tunnel-secret-creation)
- [NixOS configuration](#nixos-configuration)
- [Ingress](#ingress)
  * [TODO: Add NixOS configuration snippet](#todo-add-nixos-configuration-snippet)
  * [What the tunnel can carry](#what-the-tunnel-can-carry)
- [Troubleshooting](#troubleshooting)

<!-- tocstop -->

## General info

From [upstream docs]:

> Cloudflare Tunnel connects your infrastructure to Cloudflare through an outbound-only,
> post-quantum encrypted connection. Instead of exposing a public IP, you install a
> lightweight daemon called cloudflared on your server. It creates a persistent tunnel
> to Cloudflare's global network, so all traffic to your origins flows through Cloudflare
> — where CDN caching, WAF, Bot Management, and DDoS protection are applied automatically.

So this usage is perfect if the machine serving the apps doesn't have a public IP
(due to [CGNAT] for example) or doesn't want to expose it to the world (e.g. home router IP).
The CGNAT issue can alternatively be solved by using VPS at the public edge.

## Tunnel secret creation

Supposing Cloudflare account is created, domain connected to it with nameservers and it appears "Active" in Cloudflare, we can continue.
Here is all the commands needed to set it up. You are advised to **read the commands once before execution** so as to avoid making mistakes.

```bash
nix shell nixpkgs#cloudflared
# Writes ~/.cloudflared/cert.pem. This file is needed for tunnel/DNS management only and can be deleted from machines which don't manage tunnels afterwards.
cloudflared tunnel login
cloudflared tunnel create <tunnel-name>
# With the wildcard, a new service is only a single line of ingress rule and therefore RECOMMENDED
cloudflared tunnel route dns <tunnel-name> <'*.example.com'|'site.example.com'>
cloudflared tunnel info <tunnel-name>
# From the repository root:
nix shell nixpkgs#sops
# The location will be used quite a few times so better to save it somewhere, if not just copy it each time.
TUNNEL_LOCATION=assets/hosts/<hostname>/secrets/cf-tunnel.json
# By default created at ~/.cloudflared/ for regular users, check output of cloudflare tunnel create to see if it was somewhere else.
cp ~/.cloudflared/<UUID>.json $TUNNEL_LOCATION
# cloudflared created the file with 400 so sops can't encrypt it while it's not writable.
chmod 600 $TUNNEL_LOCATION
# For mode the whole json file should be delivered as-is and therefore binary is the most fitting, already set in `den.aspects.sys.cloudflared` secret.
# Only `git add` afterwards so plaintext doesn't end up in git history.
sops --encrypt --input-type binary --output-type binary --in-place $TUNNEL_LOCATION
```

## NixOS configuration

Now that secret is in place, moving in to wiring in NixOS configuration.
- include `den.aspects.sys.cloudflared` for the host
- set `host.settings.sys.cloudflared.tunnelID` for `services.cloudflared.tunnels` to pick up the tunnel.
Copy the <UUID> from ~/.cloudflared/<UUID>.json (or applicable location) and place it there.

Configuration is complete. You can rebuild the new host generation from here. To *actually get some local service/app* on the hostname, check out [ingress](#ingress).
After the secret is descrypted to /run/secrets by sops and tunnel displays as connected in Cloudflare dashboard, the <UUID>.json file can be deleted.
Check out `journalctl -u cloudflared-tunnel-<UUID>` or `systemctl status cloudflared-tunnel-<UUID>` in case.

## Ingress

A tunnel only carries traffic. Which hostname goes to which local service is decided
by its **ingress rules**. Each rule maps a public hostname to an origin URL that
`cloudflared` connects to from the host itself.

### TODO: Add NixOS configuration snippet

- **`default`** is the catch-all for any hostname that reaches the tunnel but matches
  no rule. It is required, and `http_status:404` is the usual choice
- **Use `127.0.0.1`, not `localhost`.** `localhost` can resolve to `::1` first, and
  the connection fails if the service only listens on IPv4.
- **The origin must really be listening there.** Check with `ss -tlnp | grep <port>`
  and `curl -I http://127.0.0.1:<port>
- **Don't put wildcard hostnames in ingress alongside specific ones**,
  because within its group it comes first and would shadow every specific hostname after it.

### What the tunnel can carry

Public hostnames through the free proxy carry HTTP(S) only. Protocols like SSH or
raw TCP need `cloudflared` on the client as well, so Git over SSH is not available
through this setup. Use HTTPS remotes instead.

## Troubleshooting

Some errors you may run into when trying to access hostname after configuration.

| Error code | Steps to undertake|
|------------|-------------------|
|    502     | Check systemctl status for the service, journal and `ss -tlnp`. This could mean e.g. local port is taken, so no serving happens. |


[upstream docs]: https://developers.cloudflare.com/tunnel/
[CGNAT]: https://localxpose.io/blog/what-is-cgnat
