# Water’s Edition project site

This directory is the static GitHub Pages site for this repository.

## Local preview

From the repository root, run:

~~~sh
python3 -m http.server 8000 --directory docs
~~~

Then open http://localhost:8000/ for English or http://localhost:8000/fr/ for French.

The site is plain HTML and CSS. It has no Node, Ruby or third-party build dependency. Internal links are relative so the site works under the repository Pages subpath. The hero screenshots are served from the versioned `media/` directory through GitHub's raw content endpoint.

## GitHub Pages

The site source is the `docs/` directory on `main`. With the Actions deployment workflow, set **Settings → Pages → Build and deployment → Source** to **GitHub Actions**. The expected project URL is:

https://rakmahefa.github.io/Dragon-Quest-IX-Waters-Edition/

The `.nojekyll` marker keeps this HTML/CSS-only site from requiring a Jekyll build. The CI workflow validates the site before publishing it with the official GitHub Pages artifact and deployment actions. In **Settings → Pages → Build and deployment → Source**, select **GitHub Actions** (not “Deploy from a branch”) to enable that workflow. The workflow deploys only after all validation and Linux tests pass.

## Validation

Run the standard-library link and markup checks:

~~~sh
python3 scripts/check_pages.py
~~~

The checker validates local page links and fragments, page metadata, image alt text, language declarations and responsive CSS. The CI workflow also installs the pinned Python build dependencies, checks Python syntax, runs the Linux setup/launcher test suite and checks that ROMs, saves and emulator states are not tracked. It does not crawl external links or replace browser testing on desktop and mobile.

## Download provenance

The downloads page points first to this fork's release page. Until this fork publishes its own release, the v0.11.4 assistant and xdelta patch remain linked as upstream reference files and are identified as such. The CI artifacts include the static site (with media) and Linux setup toolkit sources; they do not contain a game ROM, save, emulator state, compiled emulator binaries or the Windows HTML assistant. The assistant source is not present in this fork yet. For the controlled release procedure, see [RELEASING.md](../RELEASING.md).
