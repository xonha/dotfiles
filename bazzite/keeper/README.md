# Keeper.sh on Bazzite

Keeper.sh runs as a rootless Quadlet using the standalone image. That
image includes web, API, cron, worker, PostgreSQL, Redis and MCP.

The image in use is built locally, not the published `ghcr.io/ridafkih/keeper-standalone:2`.
See [Local image](#local-image).

## Installation

From a client with this repository and SSH, run `./bazzite/setup.sh keeper`.
The script requires `keeper.env` with the secrets configured and the local image
`localhost/keeper-standalone:meet`; if it does not exist, it builds the image
from `~/.local/src/keeper.sh` on the host. It installs the Quadlet without requiring
mise or a clone of the dotfiles on Bazzite.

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

## Local image

Upstream does not copy Google Meet between calendars: `conferenceData` and
`hangoutLink` are read from the source event but dropped on write, so the
mirror loses the link. The fork at `~/.local/src/keeper.sh` on bazzite carries that
data through the Google → Google flow and writes with `conferenceDataVersion=1`.

The change is not upstream. Until it is, a `podman pull` of the published
tag **reverts the behavior** — `keeper.container` points to the local tag
precisely so that a routine pull does not swap the image by accident.

### Rebuild

The source lives on bazzite, synced from the working clone:

```bash
# do clone do keeper.sh, na máquina de desenvolvimento
rsync -az --delete \
  --exclude node_modules --exclude .git --exclude dist --exclude .next --exclude .turbo \
  ./ bazzite:~/.local/src/keeper.sh/
```

```bash
# no bazzite
cd ~/.local/src/keeper.sh
podman build -f docker/standalone/Dockerfile -t localhost/keeper-standalone:meet .
systemctl --user restart keeper.service
```

The build takes a few minutes and compiles the whole monorepo. Migrations run
on their own at boot (`init-db` calls `packages/database/scripts/migrate.ts`), so
there is no manual database step.

### Going back to upstream

```bash
sed -i 's|^Image=localhost/keeper-standalone:meet|Image=ghcr.io/ridafkih/keeper-standalone:2|' \
  ~/.config/containers/systemd/keeper.container
systemctl --user daemon-reload
systemctl --user restart keeper.service
```

The `event_states.conference` column that the migration adds is additive and stays
inert in the published image — there is no need to roll back the database.

## Operation

```bash
systemctl --user status keeper.service
podman logs -f keeper
systemctl --user restart keeper.service
```

Logical database backup before swapping the image:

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
