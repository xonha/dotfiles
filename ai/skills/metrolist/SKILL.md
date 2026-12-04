---
name: metrolist
description: Work on Henrique's Metrolist fork (xonha/metrolist), a personal build of the MetrolistGroup/Metrolist YouTube Music client for Android and Arch Linux. Use for any Metrolist change, feature branch, upstream pull request, fork sync, release tag, APK or Arch package, and to decide which branch a change belongs on. Pair with the lab skill for builds.
metadata:
  short-description: Metrolist fork branches, sync and releases
---

# Metrolist fork

`xonha/metrolist` is a personal fork of `MetrolistGroup/Metrolist`. It ships only Android and Arch Linux builds. The fork's `README.md` on `base` and `main` is the source of truth; read it and the repository's `AGENTS.md` before changing anything, and trust current files over this summary.

## Branches

| Branch | Contents | How it changes |
| --- | --- | --- |
| `remote` | Mirror of the upstream commit the fork was built from (the newest stable `vX.Y.Z` tag by default, not upstream `main`). | Updated only by `sync.sh publish`. |
| `base` | That upstream commit plus fork-only commits: Omarchy startup fix, Arch packaging, fork workflows, updater URLs, `packaging/fork/`. | Commit here and push as a fast-forward, never force. The next `prepare` rebases it onto the upstream ref and `publish` pushes the result. |
| `feat/*` | One feature each, based on upstream, so it can become an upstream pull request. | Normal feature work. |
| `main` | Default branch: `base` with every branch in `packaging/fork/branches` merged in order. The app as Henrique uses it. | Regenerated and force-pushed by `sync.sh publish`. |

Never commit or merge into `main`; the next sync discards it.

## Where a change goes

- App feature that could go upstream: create `feat/<name>` from upstream, follow the repository `AGENTS.md` for its pull request, and add the branch to `packaging/fork/branches` on `base`. Order matters: a branch that builds on another is listed after it. Remove the line once upstream merges it.
- Fork-only change (CI, packaging, updater URLs, Omarchy tweaks, fork docs): commit to `base`. Never put fork-only changes in a `feat/*` branch or an upstream pull request.
- Personal feature not meant for upstream: a `feat/*` branch listed in `packaging/fork/branches` without an upstream pull request, or `base` for small changes.

## Sync

Run in the Lab from a fresh worktree of `origin/base`, with the JDK and Android SDK set up as under Lab checkouts:

```sh
packaging/fork/sync.sh prepare   # [--upstream <ref>], e.g. main
packaging/fork/sync.sh validate
packaging/fork/sync.sh publish
```

- `prepare` builds on upstream's newest stable `vX.Y.Z` tag (suffixed tags such as `-beta` are ignored); `--upstream <ref>` overrides it. It fails if `base` or a listed feature branch carries upstream commits newer than the chosen ref: rebase that branch onto the ref, or build from a newer one. It rebases `base` onto the ref and merges the features in order in a `metrolist-fork-build` worktree next to the checkout, or at `METROLIST_SYNC_WORKTREE` (absolute path; use the same one for all three steps).
- On conflicts, resolve them in that worktree, finish the merge or rebase and run `prepare` again; `git rerere` replays the resolution.
- `validate` runs the Android and desktop checks and reuses the last passing result for an identical tree.
- `publish` pushes `base`, `main` and `remote` atomically with leases and fails if any moved since `prepare`. Do not push to `base` between `prepare` and `publish`; if one moved, prepare and validate again.

Pushing, syncing and tagging need Henrique's approval.

## Upstream pull request screenshots

Every upstream pull request that changes something visible includes screenshots of the change; do not open one without them. Capture them on Henrique's phone, never with mockups or generated images:

- Ask Henrique to turn on Wireless debugging and share the pairing and connect ports, then from the Lab run `~/android-sdk/platform-tools/adb pair <phone-ip>:<pair-port> <code>` and `adb connect <phone-ip>:<connect-port>`. The ports change each time debugging is enabled.
- Install the feature branch's debug build (`./gradlew :androidApp:installDebug`), which installs `com.metrolist.music.debug` beside the release app, and capture with `adb exec-out screencap -p > <name>.png`. Show the before and after state, the new setting, and each meaningful variant.
- Commit the images to the `screenshots` branch of `xonha/metrolist`, named `<feature>-<state>.png`, and embed them in the body through `https://raw.githubusercontent.com/xonha/metrolist/screenshots/<name>.png` in an HTML table with a header row and `width="240"`.

## Releases

- Tag the published `main` commit `arch-<appVersion>-<pkgrel>` (for example `arch-14.0.1-4`). `<appVersion>` must match `gradle.properties` on that commit; the workflow verifies it. `<pkgrel>` starts at 1 for each new `appVersion` and increases for each rebuild of the same one. Never change `appVersion`.
- The `Release fork packages` workflow (`.github/workflows/arch-release.yml`) builds the Arch package `metrolist-omarchy-bin` and a signed release APK, publishes the package, `Metrolist.apk` and `SHA256SUMS` as the `arch-*` release (marked Latest), and replaces `Metrolist.apk` on the `nightly` prerelease that the Android updater follows.
- Users install or update the desktop package with `curl -LsSf https://metrolist.plu.nz/install.sh | sh`. It checks the package against `SHA256SUMS`, runs `sudo pacman -U` and skips an installed version; arguments after `sh -s --` go to pacman. The manual method is `sudo pacman -U <pkg>`. `metrolist.plu.nz` is a Cloudflare redirect on the `plu.nz` zone (see the PLUNZ decision `2026-12-04-metrolist-fork-redirect.md`): `/install.sh` goes to the raw installer on `base`, everything else to the repository.
- The APK version is `<appVersion>+<short commit>`. The build metadata makes the in-app updater follow this fork's `nightly` release, whose `target_commitish` is the built commit. The `+` also disables Sentry, whose DSN belongs to upstream.
- Secrets: `LASTFM_API_KEY` and `LASTFM_SECRET` (Henrique's own Last.fm API account); `KEYSTORE_PATH` (base64 keystore), `KEYSTORE_PASSWORD`, `KEY_ALIAS` and `KEY_PASSWORD` for the Lab's Android debug key, which also signed the APK installed on the phone. Changing that key breaks updates over the installed app. Lyprio credentials are upstream-only and unavailable; the app falls back to other lyrics providers.
- Every other workflow inherited from upstream is disabled in the fork: they run on Blacksmith runners the fork does not have. Prefer disabling over deleting, so `base` rebases stay conflict-free.

## Lab checkouts

Development runs in the Lab (`ssh lab`, see the `lab` skill), in worktrees of one repository under `/workspace`:

- `/workspace/metrolist`: the main checkout.
- `/workspace/metrolist-<feature>`: one per feature branch; check `git worktree list` for the mapping.
- Run `sync.sh` from a fresh worktree of `origin/base`.

Non-interactive SSH lacks Java on `PATH`: export `JAVA_HOME=$HOME/.local/share/mise/installs/java/temurin-25.0.5.1+2.0.LTS` (prepend its `bin` to `PATH`) and `ANDROID_HOME=$HOME/android-sdk` before `./gradlew`. `packaging/fork/android-release.sh` builds the same signed APK locally.

Lab container requirements: `ShmSize=1g` (a backup restore test stages 512 MiB in `/dev/shm`), and the `mesa` and `fontconfig` packages (Skiko needs `libGL.so.1` and `libfontconfig.so.1` for `:shared:testServerWithoutReflection`). Both live in `~/Dotfiles/bazzite/lab/`. Packages installed at runtime are lost when the container is recreated, so durable dependencies belong in the Lab Dockerfile.
