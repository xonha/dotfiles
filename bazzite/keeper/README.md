# Keeper.sh on Bazzite

Keeper.sh runs as a rootless Quadlet using the standalone image. That
image includes web, API, cron, worker, PostgreSQL, Redis and MCP.

It uses the official image, pinned to a version in `keeper.container`.
See [Upgrading](#upgrading).

## Installation

From a client with this repository and SSH, run `./bazzite/setup.sh keeper`.
The script requires `keeper.env` with the secrets configured. It installs the
Quadlet without requiring mise or a clone of the dotfiles on Bazzite.

As a manual alternative, after installing the Quadlet from this
repository:

```bash
mkdir -p ~/.config/containers/systemd ~/.local/share/keeper/data
cp bazzite/keeper/keeper.env.example \
  ~/.config/containers/systemd/keeper.env
chmod 600 ~/.config/containers/systemd/keeper.env

sed -i \
  -e "s/^BETTER_AUTH_SECRET=.*/BETTER_AUTH_SECRET=$(openssl rand -base64 32)/" \
  -e "s/^ENCRYPTION_KEY=.*/ENCRYPTION_KEY=$(openssl rand -base64 32)/" \
  ~/.config/containers/systemd/keeper.env

systemctl --user daemon-reload
systemctl --user start keeper.service
```

Open `https://keeper.plu.nz` over the internet. The DNS is a proxied CNAME
to the `bazzite-immich` Cloudflare Tunnel, whose route forwards to
`http://127.0.0.1:8088`. The public endpoint redirects visitors without a session
to `/login`. The backend keeps listening on loopback only.
Access over the tailnet at `https://bazzite.tail9319fe.ts.net:8444` remains.

A free external UptimeRobot monitor was requested for
`https://keeper.plu.nz/`, with Henrique's personal email as the recipient.
Activation depends on the link and confirmation sent by email. It checks
the HTTP availability of the login page, without validating calendar sync.

OAuth redirects use
`BETTER_AUTH_URL`. In the Google OAuth client used by `GOOGLE_CLIENT_ID`, register
`https://keeper.plu.nz` under **Authorized JavaScript origins** and these two
addresses under **Authorized redirect URIs**:

- `https://keeper.plu.nz/api/auth/callback/google` (Google login);
- `https://keeper.plu.nz/api/sources/callback/google` (calendar connection).

The domain alone is not a valid redirect URI: scheme, host and
path must match exactly. For Outlook, register
`https://keeper.plu.nz/api/auth/callback/microsoft` and
`https://keeper.plu.nz/api/sources/callback/microsoft` in the Microsoft application.
Configure separate OAuth credentials for each provider.
`WEBHOOK_PUBLIC_URL` should only be set when there is a public HTTPS
URL reachable by the providers.

## Closed registration

`keeper.plu.nz` is on the internet, so new accounts must be refused:

- **Google and email:** `REGISTRATION_EMAIL_DOMAINS=plu.nz` in `keeper.env`.
  Existing accounts keep working whatever their domain.
- **Username and password:** that setting does **not** apply. In 2.34.16
  `/api/auth/username-only/sign-up` still creates accounts (tested on a copy of the
  database). It has to be blocked in Cloudflare, with a WAF custom rule on
  the `plu.nz` zone: hostname `keeper.plu.nz` and URI path containing
  `/username-only/sign-up`, action Block. The rule is not versioned here.

## Upgrading

Migrations run on their own at boot and cannot be undone: going back to an older
image requires restoring the backup made before the upgrade.

1. Back up the database (see [Operation](#operation)).
2. Change the tag in `keeper.container` here and in
   `~/.config/containers/systemd/keeper.container` on bazzite. `setup.sh` refuses to
   replace a unit that differs.
3. Run `podman pull` for the new tag, then `systemctl --user daemon-reload` and
   `systemctl --user restart keeper.service`.

### Google Meet links

Until December 2026 this ran a fork that copied Google Meet between calendars.
The change was merged upstream (ridafkih/keeper.sh#1005) and released in 2.34.14.
Upstream copies the Meet link only when **Sync Meeting Links** is on for the source
calendar, and its migration turns that off for every existing calendar. It was
turned back on for the calendar that already had Meet events.

## Operation

```bash
systemctl --user status keeper.service
podman logs -f keeper
systemctl --user restart keeper.service
```

Logical database backup, also needed before every upgrade:

```bash
mkdir -p ~/backups/keeper
podman exec keeper su postgres -c \
  "/usr/lib/postgresql/17/bin/pg_dump -d keeper -Fc" \
  > ~/backups/keeper/keeper-$(date +%Y%m%d-%H%M%S).dump
```

The data directory belongs to the container's namespace user and cannot
be read directly from the host — hence the logical dump instead of copying the files.

Back up `~/.local/share/keeper/data` and the file
`~/.config/containers/systemd/keeper.env`. The database holds the events and the
linked accounts; the `ENCRYPTION_KEY` is needed to decrypt
CalDAV credentials.
