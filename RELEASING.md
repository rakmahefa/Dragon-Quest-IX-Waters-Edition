# Release procedure

Releases are deliberately split between local patch generation and GitHub-hosted packaging. The standard CI and release workflow never receives a clean game ROM.

## 1. Build and verify the patch locally

Use your own clean European dump and the public v0.11.0 base patch in a private workspace. Follow [source/README.md](source/README.md) and run `source/build.py` with Python 3.12, Zig 0.15.2 and xdelta3.

The builder verifies the input hashes, checks the expected Build 126–129 images, creates the VCDIFF patch, applies it again and verifies the round-trip image hash. Record the final `Patch SHA-256` printed by the command. Keep the clean ROM, base patch and temporary images outside Git and outside GitHub Actions.

## 2. Create a draft release and upload only the patch

1. Merge the intended release commit into `main`, then create and push the version tag `vX.Y.Z` at that commit. The release workflow requires the tag to point exactly to the `main` commit selected when the workflow is started.
2. Create a **draft** GitHub Release for that tag.
3. Attach exactly one locally verified `.xdelta` patch to the draft release, named exactly `waters-edition.xdelta`.
4. Do not attach a `.nds` ROM, save, emulator state, extracted game data or any private input.

The workflow refuses draft releases that contain game ROM/save/state files or anything other than exactly one `.xdelta` patch.

## 3. Publish from GitHub Actions

On the default `main` branch, open **Actions → Publish verified release → Run workflow** and provide:

- `tag`: the existing tag, for example `v0.11.5`.
- `patch_sha256`: the exact 64-character SHA-256 printed by the local builder.

The workflow first rebuilds both pinned Water emulators from the exact tagged `main` commit using the same real-build workflow used by CI. It then downloads those build artifacts, downloads the existing draft patch, checks its VCDIFF header and SHA-256 against the locally supplied value, builds the pinned browser-local WebAssembly patcher, and packages the versioned site (including the generated patcher) and Linux setup toolkit. The release includes the DeSmuME GTK3 and melonDS 8 MiB Linux x86_64 archives, `SHA256SUMS.txt`, the site archive and Linux tools archive. The downloads page links to the latest emulator package assets. The workflow refuses to overwrite assets with existing names, generates release notes from the matching English section in `CHANGELOG.md` (falling back to GitHub-generated notes), and publishes the draft.

The Pages workflow also builds the browser-local xdelta patcher from pinned xdelta-wasm/xdelta3 source. It validates the clean-game, patch and patched-output SHA-256 values in the browser, and does not upload the user's ROM. The patcher currently targets the verified v0.11.4 patch and YDQP revision 0.

The release workflow does **not** run `source/build.py`, access a ROM, use a self-hosted runner or execute any build requiring private game data. The local builder's round-trip verification remains the trusted check that the patch produces the intended image.

## CI artifacts

Pull requests and validated pushes create a 14-day Actions artifact containing:

- `waters-edition-site-<commit>.tar.gz`: the static site and its media.
- `waters-edition-linux-tools-<commit>.tar.gz`: Linux setup scripts, launchers, patches and tests.
- `SHA256SUMS.txt`: checksums for both archives.

The site artifact includes the generated browser patcher. The precompiled DeSmuME and melonDS packages are produced by the reusable `Water Linux emulator builds` workflow and attached to tagged releases. The Windows HTML setup assistant is not included because its maintainable source is not yet present in this fork.

## Non-negotiable data boundary

Never commit, cache, upload as an Actions artifact, attach to a release or print the contents of a clean ROM, patched ROM, save or emulator state. Do not expose a runner containing a ROM to pull-request code. If patch generation is automated in the future, use a private release-only self-hosted runner with no route from untrusted PR workflows, and publish only the verified `.xdelta` output.
