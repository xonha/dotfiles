# Bazzite monitoring

Deploy from the client with `bash bazzite/monitoring/setup.sh`.
The timer checks all 12 containers every five minutes, media mount, application
HTTP endpoints, SSH banner, SMB port, PostgreSQL and Redis readiness, and ML ping.
Failures appear in `journalctl --user -u bazzite-healthcheck.service`.
The monitor reports failures without restarting applications with active work.

The same setup starts `bazzite-health-endpoint.service` on loopback port 8297.
`https://monitor.plu.nz/healthz` is routed through the Cloudflare Tunnel to
that port. It returns HTTP 200 when the check script completed within the past
12 minutes, or 503 when its timestamp is missing or stale. It exposes only
`ok` or `stale`, not details of private services. A successful response does
not mean all services passed; inspect the journal for individual results.
An UptimeRobot monitor for this URL was requested for Henrique's personal
email account; activation requires confirming its email.

Optional independent Healthchecks check: create
`~/.config/bazzite-monitoring/health.env` on Bazzite, mode 600, containing
`HEALTHCHECKS_URL=https://hc-ping.com/PRIVATE_CHECK_ID`.
Use a separate check from Immich: sharing a URL lets healthy Immich heartbeats
hide failures in other services. Configure its period to five minutes and grace
time to at least three minutes and enable the email integration.

Quadlet restart policies use a 30-second retry interval and disable the start
rate limit so network or storage delays do not permanently exhaust retries.
Mediarium and Jellyfin already gate startup on the expected media disk.
Samba uses mount propagation from the parent media directory.
Immich retains its separate mount-aware recovery and serialized Compose startup.
Podman boot restart owns the Compose stack; Quadlets use systemd restart policies.

Initial audit found Lab SSH unresponsive and ML with a stale running state
(the recorded process no longer existed). Restarting Lab and stopping/starting
ML restored both probes. Lab's first health command referenced a script absent
from the installed image and caused repeated restarts. The versioned Quadlet
now runs an inline SSH banner check with `HealthOnFailure=kill`; confirm the
generated unit and actual container health after deployment.
Container-running checks for cloudflared do not prove external tunnel reachability.
On 2026-12-11 one of cloudflared's four tunnel connections hung for days while
the container stayed up: requests routed to it never answered, so Keeper's page
loaded only partly and spun forever, while loopback and tailnet were fine.
Restarting `cloudflared.service` re-registered the connections and fixed it.
The `immich:public` check fetches one URL four times
through its public domain to catch this; a FAIL there with the matching `:http`
check OK points to the tunnel, not the application.
SMB TCP checks do not validate authenticated file access or write permissions.
The `<service>:tailnet` checks cover Keeper, Jellyfin and Mediarium through
Tailscale Serve and Caddy, the only way to reach them since 2026-12-23.
No reboot or destructive recovery was performed during this audit.
