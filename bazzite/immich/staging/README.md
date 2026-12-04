# Immich staging on Bazzite

This Compose uses containers, port, PostgreSQL and media separate from production.
Never use the `UPLOAD_LOCATION` or `DB_DATA_LOCATION` from `~/immich/.env` here.

Planned operating directory: `/var/home/henrique/immich-staging`. The media
must be a COW copy at `/var/home/henrique/immich-staging/media`, created from
the backup at `/var/home/henrique/immich-backups/pre-fork-2026-10-21/media`.
The staging PostgreSQL must have its own directory under `immich-staging/`.
Port `2284` is bound to `127.0.0.1` only; do not configure Funnel.
Server, database and Redis use an internal network with no outbound Internet access. The
ML container has a second network so it can download models, but does not
publish ports.

The staging `.env` is not versioned. It must define `UPLOAD_LOCATION`,
`DB_DATA_LOCATION`, `DB_USERNAME`, `DB_DATABASE_NAME` and `DB_PASSWORD`. The ML
URL must point to `http://immich-machine-learning:3003`. Use a new password in
staging and do not copy the production `.env`. Default image: official release
`v3.3.1`; `IMMICH_SERVER_IMAGE` can select a local image of the fork after
the compatibility tests.

The `prepare.sh` script creates the `.env` with a random password and refuses to overwrite
an environment that is already prepared. It refuses to use the production media or the backup
directly; it does not start containers or change production.
For environments prepared before the split between backup and writable media,
`use_media_clone.sh` changes only the media path in the `.env` after validating
that the COW copy exists.

Safe sequence:

1. Validate the media copy (count, size and `rsync --checksum --dry-run`).
2. Restore the database dump into a new staging PostgreSQL and compare the
   `asset`/`user` counts with the dump.
3. Bring up the official release in staging and check HTTP, logs and library.
4. Build the fork image and test it only in staging. Check migrations,
   searches, stacks, jobs and rollback to the official image on the clone.
5. Before any change in production, update the copy with the recent uploads,
   create a new database dump and test its restoration.

Do not run `podman compose down -v` and do not use the staging copy as the only
backup. An earlier server image does not revert database migrations; a real
rollback requires restoring the pre-cutover dump as well.

## Parallel test of release v3.3.4

`prepare_release_test.sh` prepares `/var/home/henrique/immich-staging-v334` with
a second COW copy of the pre-fork backup, with its own database and password. The versioned
Compose accepts container names and port through variables; without them,
the original staging values stay the same. Start the parallel Compose
with `podman compose -p immich-staging-v334` to give it its own project;
this host's `podman-compose` does not expand variables in the `name` field. The parallel instance uses
`127.0.0.1:2285`, without Serve/Funnel. Restore the dump into the new PostgreSQL before
bringing up the official v3.3.4 server, and only then test the fork image on that
instance. Do not use the staging database based on the development line as
input for v3.3.4: a migration downgrade is not a safe rollback.

With the local checkout of the v3.3.4 fork as the current directory, the image can be
built on the laptop and sent to Bazzite without going through a registry:

```bash
podman build --layers -f server/Dockerfile -t localhost/immich-best-pick:v3.3.4-auto-stack .
podman save localhost/immich-best-pick:v3.3.4-auto-stack | ssh bazzite podman load
```

Sequence on Bazzite, always with `-p immich-staging-v334` in
`/var/home/henrique/immich-staging-v334`:

1. Restore the dump into the already created PostgreSQL (`immich_staging_v334_postgres`)
   with `pg_restore -U postgres -d immich --no-owner --no-acl --clean --if-exists`
   and check the counts of assets, users and stacks against the dump.
2. Bring up the official v3.3.4 and check `http://127.0.0.1:2285` and the
   migration logs.
3. Swap `IMMICH_SERVER_IMAGE` in that instance's `.env` for the fork image,
   recreate only `immich-server` and check the migration
   `1792600000000-AddAutomaticStackFlag` and `No schema drift detected`.

### Resumed on 2026-10-30

The 2026-10-21 dump was restored into the empty PostgreSQL of the v3.3.4 staging;
the counts matched: 16,127 assets, two users and 18 stacks. The official
v3.3.4 image started, applied its migration, reported no schema
divergence and answered the ping. Next, the fork's local image was loaded
on Bazzite and installed only on that staging's server. The fork's migration
ran, the new columns exist, there was no schema divergence and the ping
answered; the counts stayed the same. The environment is on local port
2285 and uses the old copy of the library, not an updated copy.

Controlled functional tests of grouping, manual selection, idempotence and
rollback are still missing, as well as evaluating quality with real photos. The
fork image was not installed in production. The fork also does not yet add new
photos to existing automatic stacks; see the plan in the checkout.

### Closure on 2026-10-30

The fork was abandoned: the `xonha/immich` repository and the local checkouts were
removed, and the Tailscale Serve/Funnel access created for the Android app was
disabled. The two stagings (`~/immich-staging` and `~/immich-staging-v334`)
were deleted with containers, networks, volumes, copied media and databases, as
were the `localhost/immich-best-pick:*` images and the build context
`~/immich-build`. The backup `~/immich-backups/pre-fork-2026-10-21` was kept and
production was not changed. For a new staging, start again from `prepare.sh`.
