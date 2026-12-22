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

After merging the site branch, select **Deploy from a branch**, branch `main`, folder `/docs` in the repository's Settings → Pages. The expected project URL is:

https://rakmahefa.github.io/Dragon-Quest-IX-Waters-Edition/

The `.nojekyll` marker keeps this HTML/CSS-only site from requiring a Jekyll build. A separate Actions deployment workflow is intentionally left to roadmap Axis 3.

## Validation

Run the standard-library link and markup checks:

~~~sh
python3 scripts/check_pages.py
~~~

The checker validates local page links and fragments, page metadata, image alt text, language declarations and responsive CSS. It does not crawl external links or replace browser testing on desktop and mobile.

## Download provenance

The downloads page points first to this fork's release page. As of this site revision, this fork has not published release assets. The v0.11.4 assistant and xdelta patch remain linked as upstream reference files and are identified as such. Do not present them as artefacts built by this fork.
