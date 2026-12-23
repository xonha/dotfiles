# Caddy (private HTTPS on plu.nz)

Caddy provides HTTPS with its own domain name to bazzite's private services on the
tailnet:

```
keeper.plu.nz ──DNS only──▶ 100.120.120.71
                            │ tailscale serve --tcp=443
                            ▼
                Caddy em 127.0.0.1:8453 ──▶ 127.0.0.1:8088 (keeper)
```

- **DNS:** each service has an `A <nome>.plu.nz → 100.120.120.71` record with
  proxy **off** (grey cloud). The IP is in Tailscale's 100.64/10 range;
  outside the tailnet the name resolves, but the connection does not open.
- **Certificate:** Let's Encrypt wildcard `*.plu.nz` via the DNS-01 challenge with
  the `caddy-dns/cloudflare` module. There is no port open to the internet, and the public
  certificate logs show only `*.plu.nz`.
- **Port 443:** bazzite has `net.ipv4.ip_unprivileged_port_start=445`, so
  rootless Caddy listens on `127.0.0.1:8453`, and Tailscale Serve forwards the
  tailnet's 443 there as plain TCP.

| Name | Destination | Note |
|---|---|---|
| `keeper.plu.nz` | `http://127.0.0.1:8088` | Keeper.sh |
| `jellyfin.plu.nz` | `http://127.0.0.1:8096` | Jellyfin |
| `mediarium.plu.nz` | `http://127.0.0.1:8264` | Mediarium |
| `crafty.plu.nz` | `https://127.0.0.1:8443` | Crafty; self-signed certificate on the backend |
| `sunshine.plu.nz` | `https://127.0.0.1:47990` | Sunshine (Flatpak, outside the repository); self-signed certificate on the backend |

Keeper, Jellyfin and Mediarium were public through the Cloudflare Tunnel until
2026-12-23. Only `immich.plu.nz` and `monitor.plu.nz` always use it; Jellyfin and
Mediarium can be switched back with [expose](../expose/README.md). The previous DNS
records are saved on bazzite in `~/.config/caddy/dns-backup-20261223.json`.

In production since 2026-11-03: `*.plu.nz` certificate issued by Let's
Encrypt and renewed by Caddy itself. The `keeper.plu.nz` record was created
through the API with the token from `caddy.env`, as were those for `crafty` and
`sunshine`. Before the migration, the host's `keeper.env`
was saved as `keeper.env.bak-20261103`.

## Cloudflare token

Create a token under *My Profile → API Tokens → Create Token → Edit zone DNS*,
restricted to the `plu.nz` zone (`Zone → DNS → Edit`). On bazzite:

```bash
cp bazzite/caddy/caddy.env.example ~/.config/containers/systemd/caddy.env
chmod 600 ~/.config/containers/systemd/caddy.env
# fill in CLOUDFLARE_API_TOKEN
```

A separate zone-admin token for `plu.nz` (`Zone → DNS → Edit`, `Zone → Single Redirect → Edit`, `Zone → Zone → Read`) lives in the gitignored `secrets.env` at the Dotfiles root as `PLUNZ_CLOUDFLARE_TOKEN`. It is used for DNS records and redirect rules such as `metrolist.plu.nz`. It is deliberately not named `CLOUDFLARE_API_TOKEN`, because `secrets.env` is exported into every shell and Wrangler would use that variable instead of its OAuth login. Caddy keeps its own DNS-only token on the host.

## Installation

```bash
./bazzite/setup.sh caddy
```

The setup builds `localhost/caddy-cloudflare:2` from the `Containerfile`,
installs the `Caddyfile` in `~/.config/caddy/`, starts `caddy.service` and configures
`tailscale serve --tcp=443`. The certificates live in `~/.local/share/caddy/data`.

## Adding a service

1. Create the record `A <nome>.plu.nz → 100.120.120.71`, DNS only. With the token
   from `caddy.env`, on bazzite:

```bash
set -a; . ~/.config/containers/systemd/caddy.env; set +a
curl -sS -X POST -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" \
  -H "Content-Type: application/json" \
  "https://api.cloudflare.com/client/v4/zones/e6140a3223b27caa89bef0e1f0ba95ef/dns_records" \
  --data '{"type":"A","name":"<nome>.plu.nz","content":"100.120.120.71","proxied":false,"ttl":1}'
```

2. Add a `@<nome> host <nome>.plu.nz` block + `handle` to the `Caddyfile`.
3. On bazzite, copy the file and reload:

```bash
scp bazzite/caddy/Caddyfile bazzite:~/.config/caddy/Caddyfile
ssh bazzite systemctl --user restart caddy.service
```

## Operation

```bash
systemctl --user status caddy.service
podman logs -f caddy
tailscale serve status            # deve listar tcp://127.0.0.1:8453 na 443
```

To update Caddy, rebuild the image:

```bash
podman build --pull -f Containerfile -t localhost/caddy-cloudflare:2 .
systemctl --user restart caddy.service
```

## Known issues

Some routers and Pi-hole drop DNS responses with a private IP
("DNS rebinding protection"). If `keeper.plu.nz` does not resolve on a
particular network, check for this or use the service's `.ts.net` address.
