# Immich — Photos and videos on Bazzite

Immich runs on `bazzite` as a rootless Compose deployment using the
`podman compose` already available on the system. The configuration follows the official
Immich Compose, with minimal adjustments for Podman, SELinux and address-restricted
access.

## Architecture

| Item | Value |
|------|-------|
| Host | `bazzite` — Bazzite Silverblue |
| Backend | Rootless Podman + `podman compose` |
| Versioned Compose | `bazzite/immich/docker-compose.yml` in this repository |
| Compose directory | `/var/home/henrique/immich/` |
| Server | `immich_server` |
| PostgreSQL | `immich_postgres` |
| Redis/Valkey | `immich_redis` |
| Machine learning | `immich_machine_learning`, CPU |
| Version | `v4.0.0`, pinned by `IMMICH_VERSION` in the host `.env` |
| PostgreSQL | 19 with VectorChord 1.5.0, upgraded from 14 on 2026-12-18 |
| Local port | `2283` |

The versioned file at `bazzite/immich/docker-compose.yml` is based on the
Compose of the current official Immich release. It contains the local adjustments for
Podman, SELinux and the LAN/Tailscale/localhost addresses. The operational copy
lives at `/var/home/henrique/immich/docker-compose.yml` on Bazzite.

The `.env` is not versioned: it contains the PostgreSQL password and
machine-specific values.

From a client with this repository and SSH, run `./bazzite/setup.sh immich`
after creating `~/immich/.env` on the host. The script validates the disk and the addresses,
installs the versioned Compose and starts the containers. It does not require mise or a
clone of the dotfiles on Bazzite.

## Storage

| Data | Path | Disk |
|-------|---------|-------|
| Compose and configuration | `/var/home/henrique/immich/` | Bazzite NVMe |
| PostgreSQL | `/var/home/henrique/immich/postgres/19` (old 14 cluster in `postgres/14.bak` until removed) | Local NVMe |
| Photos and videos | `/run/media/system/hd/immich/library` | `/dev/sdb1`, ext4, HDD |
| Model cache | Podman volume `model-cache` | Podman local storage |
| Server cache (`/cache`) | `/var/home/henrique/immich/cache` | Local NVMe, ephemeral |

PostgreSQL must not be placed in a future mergerfs/SnapRAID pool or
on a network share. The media library is kept separate to
allow a future storage migration without changing Immich's logical
architecture.

The HDD is mounted via `/etc/fstab` at `/run/media/system/hd` (see
[storage/README.md](../storage/README.md)). If the SteamOS automount takes the
disk, it shows up at `/run/media/henrique/hd` and the services fail. Before starting or updating Immich, confirm that
this path is really `/dev/sdb1`; otherwise, do not start the Compose.

## Network and access

The server is published only on a local address:

```text
127.0.0.1:2283
```

Binding only to localhost avoids startup failures when the network or Tailscale
interfaces are not ready yet. There is no port forwarding on the router. Two
addresses forward to it:

| Address | Reachable from | Through |
|---|---|---|
| `https://immich.plu.nz` | the internet | Cloudflare Tunnel (`cloudflared.container`) |
| `https://bazzite.tail9319fe.ts.net:10000` | the tailnet only | Tailscale Serve |

Cloudflare's free plan limits each upload to 100 MB, so larger videos need the
tailnet address. It also works when the tunnel is down.

To share photos, prefer Immich public links with a password and an expiry date,
disabling download and upload when they are not needed. Do not share the
administrative account.

### Tailscale Serve

The configuration is kept by the Tailscale daemon's state, not by a file in this
repository. Port 10000 was a public Funnel until 2026-12-23. To check or recreate it:

```bash
tailscale serve status            # port 10000 must say "tailnet only"
tailscale serve --bg --https=10000 http://127.0.0.1:2283
```

Do not use `tailscale funnel` here: it would put this address back on the internet.

## Operation

On `bazzite`:

```bash
cd /var/home/henrique/immich

# Estado
podman compose ps
podman ps --filter name=immich

# Logs
podman logs -f immich_server
podman logs -f immich_postgres

# A partir da máquina onde este repositório está disponível, publicar o Compose versionado
scp bazzite/immich/docker-compose.yml bazzite:/var/home/henrique/immich/docker-compose.yml

# No bazzite, validar e aplicar a configuração
cd /var/home/henrique/immich
podman compose config
podman compose up -d

# Persistência no boot
systemctl --user status podman-restart.service
```

`podman-restart.service` must stay enabled because the containers
were created with `restart=always`. The `loginctl` of user `henrique` must
keep `Linger=yes`.

The setup installs an override in
`~/.config/systemd/user/podman-restart.service.d/` with
`RequiresMountsFor=/run/media/system/hd` and an `ExecStartPre` that waits up to 60
seconds for the HDD. The wait is needed because the user manager does not wait for
system mounts. When this service fails at boot, systemd can kill the `conmon` of
containers that did start; they keep running, but Podman no longer monitors them
until they are stopped and started. The setup also refuses to start if the mount is not
`/dev/sdb1` or if `UPLOAD_LOCATION` does not exist.

The setup also enables `immich-healthcheck.timer`, which runs every five
minutes. It checks the mount, the library and Immich's local HTTP and tries to
recreate only `immich_server` via Compose when it is stopped or
inconsistent. The `immich-start.service` service also starts the server
independently of `podman-restart.service` at boot. To receive
external alerts, create on Bazzite the file
`~/.config/immich/healthcheck.env` with a private Healthchecks.io URL:

```bash
mkdir -p ~/.config/immich
printf 'HEALTHCHECKS_URL=https://hc-ping.com/SEU_TOKEN\n' > ~/.config/immich/healthcheck.env
chmod 600 ~/.config/immich/healthcheck.env
```

The URL is not versioned. The heartbeat is only sent after the mount and the
local HTTP endpoint pass the checks.

Do not use `podman compose down` as an update routine without confirming the
impact; PostgreSQL and the library are important persistent data.

### Automatic-stacks fork (staging)

The fork prototype is validated in a separate deployment before any
image swap in production. The artifacts and the procedure are in
[`staging/README.md`](staging/README.md). Staging uses copies of the database and
media, another Compose directory, its own containers and local port `2284`.
Do not point staging at this deployment's `UPLOAD_LOCATION` or
`DB_DATA_LOCATION` paths.

## MCP server (AI assistants)

`immich_mcp.sh` lets an MCP client such as Claude Code query the library. It runs
[immich-photo-manager](https://github.com/drolosoft/immich-photo-manager), a
community project, pinned by digest. Each client session starts a throwaway
container over SSH and stdio: there is no permanent service and no open port.
The container has a read-only root, no host folders and reaches Immich through
the `immich_default` network.

What the client may do is limited by the API key, not by the script. Create a key
in Immich under Account Settings > API Keys with only these permissions:

```text
album.read asset.read asset.statistics asset.view duplicate.read face.read
map.read map.search memory.read person.read person.statistics server.about
stack.read tag.read timeline.read user.read
```

Tools that write, delete, upload or share are still listed, but Immich refuses
them. Do not add `asset.download` or any write permission unless it is needed.

Save the key on Bazzite in `~/.config/immich/mcp.env` (mode 600, not versioned):

```text
IMMICH_API_KEY=...
```

`setup.sh` installs the script in `~/.local/libexec/`. Register it on the client:

```bash
claude mcp add --scope user immich -- ssh -T -o BatchMode=yes bazzite .local/libexec/immich_mcp.sh
```

Whatever the assistant reads (file names, dates, locations, albums, and
thumbnails when asked to look at photos) is sent to its model provider.

Known issue in 2.0.16 with Immich v4: searches always report `total: 0`, although
the results are returned
([#35](https://github.com/drolosoft/immich-photo-manager/issues/35)). To update,
change the digest in `immich_mcp.sh` and check that searches still work.

## Security and scope

- PostgreSQL and Redis have no ports published to the network.
- SELinux stays `Enforcing`; Immich's bind mounts use `:Z`.
- CUDA, ROCm, OpenVINO and other ML accelerations are not configured.
- Google Takeout, NAS, parity, off-site backups and additional services are not
  yet part of this deployment.

## References

- [Immich — Docker Compose](https://docs.immich.app/install/docker-compose/)
- [Immich — Sharing](https://docs.immich.app/features/sharing/)
- [Tailscale — Serve](https://tailscale.com/docs/features/tailscale-serve)

### Automatic recovery

`immich-start.service` waits for `podman-restart.service` to finish and uses the
same script as the healthcheck to validate the disk and recover the server.
Startup failures are retried after 60 seconds. The timer checks every
five minutes; its failures go to the journal, without a loop every 15 seconds.
The script also recovers a server that is running without answering the ping,
waiting for the application to become ready. No recovery removes volumes or data.
