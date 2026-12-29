"""Check Zensical's actual output, including pages outside the global navigation."""

import json
from urllib.parse import unquote, urlsplit

from generate_sdk_reference import ROOT, Links


def main():
    docs = ROOT / "docs"
    site = docs / "site"
    reference = "sdk/reference/"
    expected = {
        reference + path.stem + "/"
        for path in (docs / "source" / reference).glob("*.md")
        if path.stem != "index"
    }
    built = {str(p.parent.relative_to(site)) + "/" for p in (site / reference).glob("*/index.html")}
    if not expected or expected != built:
        raise SystemExit(f"Missing or unexpected SDK pages: {sorted(expected ^ built)}")

    items = json.loads((site / "search.json").read_text(encoding="utf-8"))["items"]
    indexed = {item["location"] for item in items if item["level"] == 1}
    missing = (expected | {reference, "sdk/architecture/"}) - indexed
    if missing:
        raise SystemExit(f"Missing from Zensical search: {sorted(missing)}")

    pages = {file.resolve(): Links(file.read_text(encoding="utf-8")) for file in site.rglob("index.html")}
    for file, page in pages.items():
        for href in page.links:
            url = urlsplit(href)
            if url.scheme or url.netloc:
                continue
            target = (file.parent / unquote(url.path)).resolve()
            if target.is_dir():
                target /= "index.html"
            if not target.is_file() or (
                url.fragment and target in pages and unquote(url.fragment) not in pages[target].ids
            ):
                raise SystemExit(f"{file.relative_to(site)}: broken link to {href}")
    print(f"Checked internal links on {len(pages)} pages and search coverage for {len(expected)} functions.")


if __name__ == "__main__":
    main()
