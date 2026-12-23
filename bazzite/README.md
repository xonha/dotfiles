# Local Development Infrastructure

All machines connected via Tailscale MagicDNS.

## Quick Reference

| Alias | Resolves to | Port | Notes |
|-------|-------------|------|-------|
| `omarchy` | `omarchy` | 22 | ThinkPad T495 — Omarchy (Arch Linux) desktop |
| `maistodos` | `maistodos` | 22 | Work machine — Arch WSL2 |
| `lab` | `bazzite` | 2224 | Arch development container; forwards local :3000 |
| `bazzite` | `bazzite` | 22 | SSH alias for the Bazzite host |

```bash
ssh omarchy      # ThinkPad T495 (Omarchy)
ssh maistodos    # work machine (Arch WSL2)
ssh lab          # Arch development container on bazzite (port 2224)
```

> **lab port forward**: `ssh lab` automatically binds local port 3000 to
> `localhost:3000` inside the development container.

> **bazzite access**: `config/ssh.conf` defines `Host bazzite` with user
> `henrique`; connect with `ssh bazzite`.

## Machines

| Host | Hardware | OS | Role |
|------|-----------|----|------|
| `omarchy` | ThinkPad T495 | Arch Linux (Omarchy) | Primary client — Hyprland desktop |
| `bazzite` | Desktop PC | Bazzite (Fedora Silverblue) | Home server — runs containers |
| `maistodos` | Work PC | Windows + Arch WSL2 | Work machine |

## Tailscale

MagicDNS resolves hostnames across all machines. No IP addresses needed for
routine work — use the hostname (e.g., `omarchy`, `bazzite`) directly in SSH
and other tools.

```bash
tailscale ip -4      # get this machine's Tailscale IP
tailscale status     # show all peers and their online/offline state
```

## Per-Machine Details

### omarchy — ThinkPad T495 (Omarchy, Arch Linux)

Primary development client. Runs Omarchy (Hyprland-based). No persistent
services. SSH access via the `omarchy` alias. Formerly aliased `laptop`,
running a hand-rolled CachyOS/Hyprland/Noctalia desktop before migrating to
Omarchy — see CLAUDE.md's Stow Layout notes for what's still versioned as
Hyprland overrides on top of Omarchy's defaults.

### bazzite — Bazzite Host

Home server running rootless Podman workloads. `lab`, `crafty`, `keeper`,
and `samba` run as systemd user services; Immich runs through
Podman Compose. SSH access via direct connection (`ssh <your-user>@bazzite`). The `lab` alias lands
on the development container through port 2224.

### maistodos — Work Machine (Arch WSL2)

Windows host running Arch Linux under WSL2. **Tailscale runs on the Windows
host** — not inside WSL2. Reachability depends on Tailscale being active on
the Windows side. If `ssh maistodos` fails, verify Tailscale is running in
the Windows system tray (not just in the WSL2 environment).

## Services on bazzite

| Service | Deployment | Ports | Purpose |
|---------|------------|--------|---------|
| `lab` | Quadlet rootless | SSH `2224` | Arch development environment (see [lab/README.md](lab/README.md)) |
| `crafty` | Quadlet rootless | `8443`, `https://crafty.plu.nz` (tailnet only), `25565` | Minecraft server manager (see [crafty/README.md](crafty/README.md)) |
| `keeper` | Quadlet rootless | local `8088`, `https://keeper.plu.nz` (tailnet only), Tailscale Serve `8444` | Calendar sync and MCP server (see [keeper/README.md](keeper/README.md)) |
| `caddy` | Quadlet rootless | local `8453`, Tailscale Serve TCP `443` | HTTPS for private `*.plu.nz` names (see [caddy/README.md](caddy/README.md)) |
| `jellyfin` | Quadlet rootless | local `8096`, `https://jellyfin.plu.nz` (tailnet only), Tailscale Serve `8450` | Media server (see [jellyfin/README.md](jellyfin/README.md)) |
| `mediarium` | Quadlet rootless | local `8264`, `https://mediarium.plu.nz` (tailnet only), Tailscale Serve `8449` | Media manager (see [mediarium/README.md](mediarium/README.md)) |
| `bazzite-expose` | systemd user service | local `8298`, Tailscale Serve `8451` | Public/private switch for services (see [expose/README.md](expose/README.md)) |
| `samba` | Quadlet rootless | Tailscale `445` | Storage shared over the tailnet (see [samba/README.md](samba/README.md)) |
| `immich` | Podman Compose | `2283` | Photo and video library (see [immich/README.md](immich/README.md)) |

The media HD used by Immich, Jellyfin, Mediarium and Samba is mounted from
`/etc/fstab` at `/run/media/system/hd` (see [storage/README.md](storage/README.md)).

SSH, Lab, Crafty, Minecraft, Sunshine and Steam Remote Play are reachable only
over Tailscale, and SSH accepts keys only (see [access/README.md](access/README.md)).

## Setup from a client

From a machine with this repository, SSH access to `bazzite`, and `tar`:

```bash
./bazzite/setup.sh                 # choose services interactively
./bazzite/setup.sh lab crafty      # configure selected services
./bazzite/setup.sh caddy           # HTTPS for private *.plu.nz names
```

Set `BAZZITE_SSH_HOST` to use another SSH alias. The script sends only the
required setup files to a temporary directory on the host and removes them
afterward. It does not require mise or a persistent clone of this repository
on the Bazzite host. Quadlet files are installed under
`~/.config/containers/systemd/`; Immich's Compose file goes under `~/immich/`.
The setup enables user linger so the services can start without an active SSH
session.
An existing file that differs from the versioned copy must be reviewed before
the setup can replace it.

Set up service-specific secrets and storage first, as described in each
service's README. The Lab container still maintains its own clone of the
dotfiles inside its isolated home.

Manage services on `bazzite`:

```bash
systemctl --user status lab.service
systemctl --user start lab.service
```

## Troubleshooting

### Peer shows offline in `tailscale status`

**Symptom**: `tailscale status` lists the target machine as offline or
`ssh <alias>` times out immediately.

**Diagnosis**: Tailscale is not running on the remote host.

**Recovery**: Log into the remote machine via another path (bazzite, local
keyboard) and start Tailscale:

```bash
sudo systemctl start tailscaled   # Linux hosts
# Windows: resume Tailscale from the system tray
```

---

### `ssh lab` times out or refuses (container stopped)

**Symptom**: `tailscale status` shows `bazzite` as **online**, but `ssh lab`
hangs or returns "Connection refused".

**Diagnosis**: The `lab` container on `bazzite` is not running. Verify:

```bash
ssh <your-user>@bazzite
systemctl --user status lab.service
```

**Recovery**:

```bash
systemctl --user start lab.service
```

---

### `ssh maistodos` times out (Windows Tailscale not running)

**Symptom**: `tailscale status` shows `maistodos` as offline even though the
Windows machine is powered on.

**Diagnosis**: Tailscale is running **only inside WSL2**, not on the Windows
host. WSL2-only Tailscale does not expose the machine to the network.

**Recovery**: Open the Tailscale app in the Windows system tray and ensure it
is connected. Tailscale must run at the Windows level for `maistodos` to be
reachable.

---

### `bazzite` is powered off (lab and bazzite both unreachable)

**Symptom**: Both `ssh lab` and `ssh <your-user>@bazzite` fail
simultaneously. `tailscale status` shows `bazzite` as offline.

**Diagnosis**: This is distinct from the container-stopped case — the entire
`bazzite` machine is offline, including `lab`.

**Recovery**: Power on `bazzite`. `lab.service` starts automatically on
boot via the user service. No manual intervention is needed once the machine
is on and Tailscale reconnects.

## Typical Workflow

- Code on `omarchy` (Arch, local editor) or inside `lab` (SSH + Neovim).
- Services on `bazzite` accessible from any machine via Tailscale.
- Work tasks on `maistodos` (WSL2 Arch for dev, Windows for meetings/Office).
