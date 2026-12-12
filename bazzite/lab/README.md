# Lab — Arch development environment on Bazzite

`bazzite` runs a single rootless Podman machine called `lab`, based on
Arch Linux. It uses Bash with Starship and receives the same catalog of
development packages defined in the repository.

| Instance | Purpose | SSH | Workspace | Persistent home |
|---|---|---|---|---|
| `lab` | Development | `2224` | `~/lab/workspace` | `lab-home` volume |

The image is built from `bazzite/lab/Dockerfile`. The workspace is a normal
folder on Bazzite and the persistent home lives in the `lab-home` volume. On the first
start, the container clones `https://github.com/xonha/dotfiles.git` into
`~/dotfiles` and runs `bash setup/apply_mise_dotfiles.sh --backup-conflicts --yes` from that clone.

The image also installs the shared libraries that headless Chromium needs
(Playwright screenshots and browser tests), since Lab has no desktop to pull
them in. Browsers themselves stay per project in `~/.cache/ms-playwright`.

## Installation and update

To orchestrate the installation from a client with SSH, use
`./bazzite/setup.sh lab` at the root of this repository. That flow sends the files
temporarily, installs the Quadlet and builds the image on Bazzite; the host does not
need mise or a persistent clone of the dotfiles. The clone described
below is created inside the `lab` container.

If the repository is already on Bazzite, the local installer can also be
run directly:

```bash
cd ~/Dotfiles
./bazzite/lab/setup.sh
```

The installer creates `~/lab/workspace`, builds the image, reloads the `lab`
Quadlet unit and enables linger so the service starts at boot.

## Definition of Done for the recreation

A recreation of `lab` is only complete when:

- `lab.service` is active and `ssh lab` works;
- `~/dotfiles` exists inside `lab` and is a clean clone of the repository;
- `bash setup/apply_mise_dotfiles.sh --backup-conflicts --yes` was run from `~/dotfiles`;
- the login uses Bash;
- `config/bash.conf`, `bash_profile`, `config/tmux.conf` and `config/starship.toml` are
  present in the user's home;
- `starship` and `tmux` are available;
- `node -v` responds in an interactive session with mise's Node (see below);
- `blesh` is installed from the AUR (with an upstream build as a fallback) and an
  interactive Bash session exposes `BLE_VERSION`;
- `rtk` resolves to `/usr/local/bin/rtk` (mise) and `~/.claude/settings.json`
  contains the `rtk hook claude` hook;
- the checksums of the applied configuration were compared with the repository.

Foot stays outside the container: it is a graphical configuration of the host that opens the
SSH connection. Therefore, its validation happens on the Omarchy/Bazzite host, not inside
`lab`.

## Node

Node comes from mise, not nvm. The `setup/pkg_server.sh` stage declares the
version in `/etc/mise/config.toml` and installs it in `/usr/local/share/mise` during
the image build, outside the `lab-home` volume; this way, each rebuild updates
Node even with the persistent home. `config/bash.conf` activates mise in
interactive sessions, and `NPM_CONFIG_PREFIX` makes `npm install -g` install into
`~/.local`. A user's `~/.config/mise/config.toml` takes precedence over the
system version. Old nvm installations in `~/.nvm` stay in the volume and
can be deleted manually.

## RTK

`rtk` also comes from the system mise: `setup/pkg_server.sh` writes
`tools.rtk` to `/etc/mise/config.toml` and creates `/usr/local/bin/rtk` pointing
to mise's shim, so that the `rtk hook claude` hook works even in
non-interactive shells. Since `~/.claude` lives in the `lab-home` volume, `/start.sh`
runs `setup/rtk.sh` on every start to (re)install the global hook for
Claude Code and OpenCode; the command is idempotent and a failure does not
stop SSH from coming up.

Validation:

```bash
command -v rtk                       # /usr/local/bin/rtk
grep -n 'rtk hook claude' ~/.claude/settings.json
rtk gain
```

## Access

```bash
ssh lab
podman exec -it -u henrique lab bash
```

The SSH alias forwards local port `3000` to port `3000` inside the
environment.

## Podman inside `lab`

`lab` runs its own rootless Podman, isolated from Bazzite's services.
`docker` is the `podman-docker` shim and `docker-compose` is the provider of
`podman compose` (`config/containers/compose.conf`).

- `lab.container` passes through `/dev/fuse` and `/dev/net/tun`, disables the
  SELinux label and uses `Unmask=ALL` so the inner containers can mount `/proc`.
  `SeccompProfile=unconfined` allows the `sethostname` that `crun` runs
  in each inner container; without it, `podman run` fails with
  `crun: sethostname: Operation not permitted`.
- The Dockerfile delegates IDs `1-999` and `1001-65535` to the user in
  `/etc/subuid`/`/etc/subgid`, the only ones mapped by the outer `keep-id`.
- `containers.conf` (in `/etc/containers/containers.conf.d/10-lab.conf`) uses
  `cgroupfs` and file-based events, since there is no systemd. Without delegated cgroups,
  CPU/memory limits per inner container are not enforced.
- `/start.sh` creates `/run/user/1000` and starts `podman system service`, and
  `config/bash.conf` exports `XDG_RUNTIME_DIR` and `DOCKER_HOST` in SSH sessions.

Validation:

```bash
podman info --format '{{.Host.Security.Rootless}} {{.Store.GraphDriverName}}'
podman run --rm docker.io/library/alpine echo ok
docker compose version
echo "$DOCKER_HOST"
```

Ports published by the inner containers live on the `lab` network; access them
through the SSH forwarding (for example, port `3000`).

## Management

```bash
systemctl --user status lab.service
systemctl --user restart lab.service
journalctl --user -u lab.service -f
```

The container runs `sshd` in the foreground and has a healthcheck that validates
the SSH banner every 30 seconds. If the daemon hangs after opening the port,
after 10 consecutive failures (about 5 minutes) the healthcheck marks the container
as unhealthy, Podman terminates it and `lab.service` restarts it
automatically. With 3 failures, a heavy build on the same host once took down
a Lab that was working; that is why `setup.sh` also builds the image with
`nice -n 19 ionice -c 3`, yielding CPU and disk to the Lab and the other services.

To fully recreate the machine, stop the unit, remove the container and the
`lab-home` volume, and run `./bazzite/lab/setup.sh` again. The `~/lab/workspace`
directory must be preserved if it holds code.
