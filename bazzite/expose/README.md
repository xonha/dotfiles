# Expose (public/private switch)

A page with one button per service, for the phone, and a command that does the same:

- `https://bazzite.tail9319fe.ts.net:8451` (tailnet only)
- `ssh bazzite expose [status]`, `ssh bazzite expose jellyfin on|off|status`

It changes only the service's DNS record. The name stays the same:

| State | DNS record | Path |
|---|---|---|
| Public | `CNAME` to the Cloudflare Tunnel, proxied | Cloudflare Tunnel |
| Private | `A` to `100.120.120.71`, DNS only | Tailscale Serve and [Caddy](../caddy/README.md) |

The tunnel keeps its routes for private services. They cannot be reached there: with
the private record, Cloudflare answers 403 (error 1002). Resolvers cache the record
for up to 5 minutes, so a change is not immediate everywhere.

Nothing is stored locally: the state is read from Cloudflare on every request. An
"unexpected DNS" state means the record matches neither row above.

## Access

`expose.py` listens on `127.0.0.1:8298`, and Tailscale Serve publishes it. It accepts
only the Tailscale account that owns bazzite, from the `Tailscale-User-Login` header
that Serve sets. Tagged devices (friends) have no login and get 403. Never route this
port through the Cloudflare Tunnel or Caddy: neither sets that header.

It uses the DNS-only token in `caddy.env`.

## Services

The list is fixed in `SERVICES`: Jellyfin and Mediarium, which both require login.

Keeper is left out on purpose. Its username/password sign-up stays open, so it needs
to be blocked first (see "Closed registration" in the
[Keeper README](../keeper/README.md)).

To add a service, give it a route in both the Cloudflare Tunnel and the `Caddyfile`,
then add it to `SERVICES`. The tunnel is taken from the `immich.plu.nz` record.

## Installation and operation

```bash
./bazzite/expose/setup.sh        # from a client; also applies updates
ssh bazzite systemctl --user status bazzite-expose.service
ssh bazzite journalctl --user -u bazzite-expose.service   # changes made on the page
```
