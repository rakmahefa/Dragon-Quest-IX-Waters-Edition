# Water’s Edition project site

This directory is the static GitHub Pages site for this repository.

## Local preview

From the repository root, run:

~~~sh
python3 -m http.server 8000 --directory docs
~~~

Then open http://localhost:8000/ for English or http://localhost:8000/fr/ for French.

The site pages are static HTML and CSS. The local ROM patcher is a separate generated WebAssembly app under `prepare-engine/app/`; its source is cloned at pinned commits and built by the Pages workflow. Internal links are relative so the site works under the repository Pages subpath. The hero screenshots are served from the versioned `media/` directory through GitHub's raw content endpoint.

## GitHub Pages

The site source is the `docs/` directory on `main`. With the Actions deployment workflow, set **Settings → Pages → Build and deployment → Source** to **GitHub Actions**. The expected project URL is:

https://rakmahefa.github.io/Dragon-Quest-IX-Waters-Edition/

The `.nojekyll` marker keeps this HTML/CSS-only site from requiring a Jekyll build. The CI workflow validates the site before publishing it with the official GitHub Pages artifact and deployment actions. It deploys only after all validation and Linux tests pass.

## Validation

Run the standard-library link and markup checks:

~~~sh
python3 scripts/check_pages.py
~~~

The checker validates local page links and fragments, page metadata, image alt text, language declarations and responsive CSS, including both ROM preparation pages. The CI workflow installs the pinned Python build dependencies, checks Python syntax, builds the local xdelta WebAssembly engine, runs a synthetic VCDIFF round-trip test, runs the Linux setup/launcher test suite and checks that ROMs, saves and emulator states are not tracked. It does not crawl external links or replace manual browser testing on desktop and mobile.

## Download provenance

The downloads page points first to this fork's release page. Until this fork publishes its own release, the v0.11.4 assistant and xdelta patch remain linked as upstream reference files and are identified as such. The Pages deployment artifact includes the static site, media and the generated WebAssembly patcher. The patcher is built from pinned xdelta-wasm and xdelta3 commits. Its build intentionally omits secondary compression support because the published Water patch uses standard VCDIFF with secondary compression disabled; it does not run the upstream xz 5.4.6 build script. The local engine performs input checksums, patching and output checksums in the browser, and uses the same-origin StreamSaver service worker to save the result locally. No ROM bytes are sent to Pages or another server. The CI build does not use a ROM, save, BIOS or firmware. For the controlled emulator release procedure, see [RELEASING.md](../RELEASING.md).


## Browser ROM patcher build

For a local preview of the complete patcher, install Git, Node.js/npm and Emscripten 5.0.3, then run:

~~~sh
python scripts/build_rom_patcher.py
python3 -m http.server 8000 --directory docs
~~~

Open http://localhost:8000/prepare.html. The generated files in `docs/prepare-engine/app/` are ignored by Git; the tracked wrapper displays a local-preview note until the app has been built. The helper pins both upstream commits, verifies them, reduces the worker's source cache to 32 MiB and disables unused secondary compression codecs in the WebAssembly build. It does not download or inspect any game data.
