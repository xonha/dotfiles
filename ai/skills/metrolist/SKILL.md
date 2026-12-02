---
name: metrolist
description: Work on Henrique's Metrolist fork (xonha/metrolist), a personal build of the MetrolistGroup/Metrolist YouTube Music client for Android and Arch Linux. Use for any Metrolist change, feature branch, upstream pull request, fork sync, release tag, APK or Arch package, and to decide which branch a change belongs on. Pair with the lab skill for builds.
metadata:
  short-description: Metrolist fork branches, sync and releases
---

# Metrolist fork

`xonha/metrolist` is a personal fork of `MetrolistGroup/Metrolist`. It ships only Android and Arch Linux builds. The fork's `README.md` on `fork/base` and `main` is the source of truth; read it and the repository's `AGENTS.md` before changing anything, and trust current files over this summary.

## Branches

| Branch | Contents | How it changes |
| --- | --- | --- |
| `remote/main` | Mirror of upstream `main`. Default base for pull requests inside the fork. | Updated only by `sync.sh`. |
| `fork/base` | Upstream `main` plus fork-only commits: Omarchy startup fix, Arch packaging, fork workflows, updater URLs, `packaging/fork/`. | Commit here, then sync. Rebased onto upstream by `sync.sh`. |
| `feat/*` | One feature each, based on upstream `main`, so it can become an upstream pull request. | Normal feature work. |
| `main` | Default branch: `fork/base` with every branch in `packaging/fork/branches` merged in order. The app as Henrique uses it. | Regenerated and force-pushed by `sync.sh`. |

Never commit or merge into `main`; the next sync discards it.

## Where a change goes

- App feature that could go upstream: create `feat/<name>` from upstream `main`, follow the repository `AGENTS.md` for its pull request, and add the branch to `packaging/fork/branches` on `fork/base`. Order matters: a branch that builds on another is listed after it. Remove the line once upstream merges it.
- Fork-only change (CI, packaging, updater URLs, Omarchy tweaks, fork docs): commit to `fork/base`. Never put fork-only changes in a `feat/*` branch or an upstream pull request.
- Personal feature not meant for upstream: a `feat/*` branch listed in `packaging/fork/branches` without an upstream pull request, or `fork/base` for small changes.

Then run `packaging/fork/sync.sh` (dry run) and `packaging/fork/sync.sh --push`. It rebases `fork/base` onto upstream `main`, rebuilds `main`, force-pushes both with leases, and points `remote/main` at upstream `main`. It stops at conflicts that `git rerere` cannot replay; resolve them in the printed worktree and run it again. Pushing, syncing and tagging need Henrique's approval.

## Upstream pull request screenshots

Every upstream pull request that changes something visible includes screenshots of the change; do not open one without them. Capture them on Henrique's phone, never with mockups or generated images:

- Ask Henrique to turn on Wireless debugging and share the pairing and connect ports, then from the Lab run `~/android-sdk/platform-tools/adb pair <phone-ip>:<pair-port> <code>` and `adb connect <phone-ip>:<connect-port>`. The ports change each time debugging is enabled.
- Install the feature branch's debug build (`./gradlew :androidApp:installDebug`), which installs `com.metrolist.music.debug` beside the release app, and capture with `adb exec-out screencap -p > <name>.png`. Show the before and after state, the new setting, and each meaningful variant.
- Commit the images to the `pr-screenshots` branch of `xonha/metrolist`, named `<feature>-<state>.png`, and embed them in the body through `https://raw.githubusercontent.com/xonha/metrolist/pr-screenshots/<name>.png` in an HTML table with a header row and `width="240"`.

## Releases

- Tag a `main` commit `arch-<appVersion>-<pkgrel>` (for example `arch-14.0.1-4`), increasing `<pkgrel>` for each build of the same `appVersion`. Never change `appVersion`.
- The `Release fork packages` workflow (`.github/workflows/arch-release.yml`) builds the Arch package `metrolist-omarchy-bin` and a signed release APK, publishes both with `SHA256SUMS` as the `arch-*` release, and replaces `Metrolist.apk` on the `nightly` prerelease.
- The APK version is `<appVersion>+<short commit>`. The build metadata makes the in-app updater follow this fork's `nightly` release, whose `target_commitish` is the built commit. The `+` also disables Sentry, whose DSN belongs to upstream.
- Secrets: `LASTFM_API_KEY` and `LASTFM_SECRET` (Henrique's own Last.fm API account); `KEYSTORE_PATH` (base64 keystore), `KEYSTORE_PASSWORD`, `KEY_ALIAS` and `KEY_PASSWORD` for the Lab's Android debug key, which also signed the APK installed on the phone. Changing that key breaks updates over the installed app. Lyprio credentials are upstream-only and unavailable; the app falls back to other lyrics providers.
- Every other workflow inherited from upstream is disabled in the fork: they run on Blacksmith runners the fork does not have. Prefer disabling over deleting, so `fork/base` rebases stay conflict-free.

## Lab checkouts

Development runs in the Lab (`ssh lab`, see the `lab` skill), in worktrees of one repository under `/workspace`:

- `/workspace/metrolist-fork`: `fork/base`; run `sync.sh` from here.
- `/workspace/metrolist-<feature>`: one per `feat/*` branch; check `git worktree list` for the mapping.
- `/workspace/metrolist`: detached scratch checkout.

Non-interactive SSH lacks Java on `PATH`: export `JAVA_HOME=$HOME/.local/share/mise/installs/java/temurin-25.0.5.1+2.0.LTS` (prepend its `bin` to `PATH`) and `ANDROID_HOME=$HOME/android-sdk` before `./gradlew`. `packaging/fork/android-release.sh` builds the same signed APK locally.
