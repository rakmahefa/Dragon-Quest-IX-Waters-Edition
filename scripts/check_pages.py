#!/usr/bin/env python3
"""Validate the static Pages site using only the Python standard library."""
from __future__ import annotations

from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit
import posixpath
import sys

ROOT = Path(__file__).resolve().parents[1]
SITE = ROOT / "docs"
BASE_URL = "https://pages.invalid/"


class PageParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__(convert_charrefs=True)
        self.ids: set[str] = set()
        self.duplicate_ids: set[str] = set()
        self.links: list[tuple[str, str, int]] = []
        self.images_without_alt: list[int] = []
        self.lang = ""
        self.title_seen = False

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        values = dict(attrs)
        if values.get("id"):
            element_id = values["id"] or ""
            if element_id in self.ids:
                self.duplicate_ids.add(element_id)
            self.ids.add(element_id)
        if tag == "html":
            self.lang = values.get("lang", "") or ""
        if tag == "title":
            self.title_seen = True
        if tag == "img" and "alt" not in values:
            self.images_without_alt.append(self.getpos()[0])
        for attr in ("href", "src"):
            target = values.get(attr)
            if target:
                self.links.append((attr, target, self.getpos()[0]))


def load_pages() -> dict[str, tuple[str, PageParser]]:
    pages: dict[str, tuple[str, PageParser]] = {}
    for path in sorted(SITE.rglob("*.html")):
        relative = path.relative_to(SITE).as_posix()
        source = path.read_text(encoding="utf-8")
        parser = PageParser()
        parser.feed(source)
        parser.close()
        pages[relative] = (source, parser)
    return pages


def resolve_target(source_page: str, href: str) -> tuple[str, str]:
    parsed = urlsplit(href)
    path = unquote(parsed.path)
    if not path:
        target = source_page
    else:
        target = posixpath.normpath(posixpath.join(posixpath.dirname(source_page), path))
        if target == ".":
            target = "index.html"
        if target.endswith("/"):
            target += "index.html"
    return target, unquote(parsed.fragment)


def main() -> int:
    errors: list[str] = []
    pages = load_pages()
    if not pages:
        print("No HTML pages found under docs/", file=sys.stderr)
        return 1

    for relative, (source, parser) in pages.items():
        if not parser.lang:
            errors.append(f"{relative}: missing <html lang>")
        if not parser.title_seen:
            errors.append(f"{relative}: missing <title>")
        if 'name="viewport"' not in source:
            errors.append(f"{relative}: missing responsive viewport metadata")
        if parser.images_without_alt:
            errors.append(f"{relative}: images missing alt text on lines {parser.images_without_alt}")
        if parser.duplicate_ids:
            errors.append(f"{relative}: duplicate element IDs {sorted(parser.duplicate_ids)}")

        for attr, href, line in parser.links:
            parsed = urlsplit(href)
            if parsed.scheme or href.startswith("//"):
                continue
            target, fragment = resolve_target(relative, href)
            target_path = SITE / target
            if not target_path.is_file():
                errors.append(f"{relative}:{line}: broken local {attr} '{href}' (target: {target})")
                continue
            if fragment:
                if target not in pages:
                    target_parser = PageParser()
                    target_parser.feed(target_path.read_text(encoding="utf-8"))
                    target_parser.close()
                    target_ids = target_parser.ids
                else:
                    target_ids = pages[target][1].ids
                if fragment not in target_ids:
                    errors.append(f"{relative}:{line}: missing fragment '#{fragment}' in {target}")

    css = SITE / "assets" / "site.css"
    if not css.is_file():
        errors.append("docs/assets/site.css: missing stylesheet")
    else:
        css_text = css.read_text(encoding="utf-8")
        if "@media (max-width:" not in css_text:
            errors.append("site.css: missing responsive breakpoints")

    expected = {
        "index.html", "install.html", "guides.html", "changes.html", "downloads.html", "prepare.html",
        "fr/index.html", "fr/install.html", "fr/guides.html", "fr/changes.html", "fr/downloads.html", "fr/prepare.html",
        "prepare-engine/index.html",
    }
    for missing in sorted(expected - pages.keys()):
        errors.append(f"missing required page: {missing}")

    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"Pages check passed: {len(pages)} HTML pages, local links, fragments and responsive metadata.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
