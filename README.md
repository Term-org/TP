# TP (Term Packages)

The package build system and the main apt repository of TermOne, TermTwo, TermThree and TermFour.
It does not use termux-packages or Docker: a bash script builds the recipes of this repository
directly on the runner with the Android NDK.

## How it works

- `packages/<name>/build.sh` is a recipe: version, source URL and SHA-256, description, license and
  optionally `tp_step_configure`, `tp_step_make` and `tp_step_install` to replace the defaults
  (autotools: `./configure --host=... --prefix=...`, `make`, `make install DESTDIR=...`).
- `scripts/tp-build.sh <application-id> <arch> <package>...` builds the packages in that order.
  Everything is built for the prefix of the app, `/data/data/<application-id>/files/rootdir/usr`,
  so every package is built once per app and architecture.
- Finished packages are installed into a private sysroot, so later packages find their headers
  and libraries. Scripts get their shebang pointing into the prefix.
- Every package becomes a `.deb`. `scripts/build-apt-repo.sh` turns them into signed apt
  repositories that are published on GitHub Pages:

      https://term-org.github.io/TP/<applicationId>

## Adding a package

1. Create `packages/<name>/build.sh`. Get the SHA-256 of the source archive with
   `scripts/tp-hash.sh <url>` and compare it with the checksum the project publishes.
2. Add the name to `packages.toml`, after the packages it needs at build time
   (`TP_PKG_BUILD_DEPENDS`).
3. Run the **Build packages** workflow.

## Setup

Run `bash scripts/make-signing-key.sh`, commit `keys/term-packages.gpg`, store `private-key.asc` in
the secret `TERM_GPG_PRIVATE_KEY` and delete the file. In **Settings > Pages** set the source to
**GitHub Actions**.