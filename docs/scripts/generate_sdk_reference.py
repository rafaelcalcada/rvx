"""Generate and validate the RVX SDK Markdown after running docs/Doxyfile."""

import sys
import xml.etree.ElementTree as ET
from collections import Counter
from html.parser import HTMLParser
from pathlib import Path

from jinja2 import Environment, FileSystemLoader, StrictUndefined, TemplateError
from markdown import markdown
from markdown.extensions.toc import slugify
from sdk_api import Function, literal, read_api

ROOT = Path(__file__).resolve().parents[2]


def anchor(module: str) -> str:
    return slugify(module, "-")


def render(templates: Path, functions: list[Function]) -> dict[str, str]:
    env = Environment(
        loader=FileSystemLoader(templates),
        undefined=StrictUndefined,
        trim_blocks=True,
        lstrip_blocks=True,
        keep_trailing_newline=True,
    )
    env.filters.update(
        anchor=anchor, literal=literal, cell=lambda s: s.replace("|", r"\|").replace("\n", " ")
    )
    page = env.get_template("function.md.j2")
    pages = {f.name + ".md": page.render(function=f) for f in functions}
    pages["index.md"] = env.get_template("index.md.j2").render(functions=functions)
    return pages


class Links(HTMLParser):
    def __init__(self, content: str):
        super().__init__()
        self.links = []
        self.ids = []
        self.feed(content)

    def handle_starttag(self, tag, attrs):
        attributes = dict(attrs)
        if tag == "a" and "href" in attributes:
            self.links.append(attributes["href"])
        if "id" in attributes:
            self.ids.append(attributes["id"])


def check_pages(functions: list[Function], pages: dict[str, str]) -> list[str]:
    """Check actual template output, excluding links in fenced examples."""
    parsed = {
        name: Links(
            markdown(
                body, extensions=["meta", "md_in_html", "attr_list", "tables", "fenced_code", "admonition"]
            )
        )
        for name, body in pages.items()
    }
    index = parsed["index.md"]
    targets = Counter(href for href in index.links if "/" not in href and href.endswith(".md"))
    expected = Counter(f.name + ".md" for f in functions)
    errors = []
    for name in sorted(targets.keys() | expected.keys()):
        if targets[name] != 1 or expected[name] != 1 or name not in parsed:
            errors.append(f"Missing, duplicate or unexpected index entry: {name}")
    for f in functions:
        name = f.name + ".md"
        if name not in parsed:
            continue
        category = anchor(f.module)
        links = parsed[name].links
        if not category or index.ids.count(category) != 1 or f"index.md#{category}" not in links:
            errors.append(f"{name}: missing or ambiguous category link for {f.module}")
        for href in links:
            target = href.partition("#")[0]
            if target.endswith(".md") and "/" not in target and target not in parsed:
                errors.append(f"{name}: broken link to {href}")
        for ref in f.see_also:
            if ref + ".md" not in links or not ref.isidentifier() or ref == "index":
                errors.append(f"{name}: invalid link for @see {ref}")
    return errors


def meaningful(value: str) -> bool:
    return any(c.isalpha() or c.isdigit() for c in value) and value.strip().rstrip(".").casefold() not in {
        "todo",
        "tbd",
        "fixme",
        "placeholder",
    }


def generate(root: Path) -> bool:
    root = root.resolve()
    headers, functions = read_api(root)
    output = root / "docs/source/sdk/reference"
    if output.resolve() != output:
        raise ValueError(f"Refusing to write through a symlink: {output}")

    errors = []
    missing = Counter()
    documented = 0
    for f in functions:
        before = len(errors)
        if not (meaningful(f.brief) or meaningful(f.description)):
            missing["descriptions"] += 1
            errors.append(f"{f.name}: missing description")
        for param in f.parameters:
            if param.name and not meaningful(param.description):
                missing["parameters"] += 1
                errors.append(f"{f.name}: missing @param {param.name}")
        for name in f.unknown_params:
            errors.append(f"{f.name}: unknown @param {name}")
        if f.return_type != "void" and (
            not (meaningful(f.returns) or f.values) or not all(map(meaningful, f.values.values()))
        ):
            missing["returns"] += 1
            errors.append(f"{f.name}: missing @return or @retval description")
        if len(errors) == before:
            documented += 1

    pages = render(root / "docs/templates", functions)
    broken = check_pages(functions, pages)
    errors.extend(broken)
    if not errors:
        output.mkdir(exist_ok=True, parents=True)
        for file in output.glob("*.md"):
            if file.is_symlink():
                raise ValueError(f"Refusing to write through a symlink: {file}")
            if file.name not in pages:
                file.unlink()
        for name, content in pages.items():
            (output / name).write_text(content, encoding="utf-8", newline="\n")
        if {p.name for p in output.glob("*.md")} != pages.keys():
            errors.append("Generated files differ from the expected page set")

    print("RVX SDK Documentation Coverage")
    print(f"Public headers:       {headers:4}")
    print(f"Public functions:     {len(functions):4}")
    print(f"Documented functions: {documented:4}")
    print(f"Generated pages:      {len(pages) - 1 if not errors else 0:4}")
    print(f"Missing descriptions: {missing['descriptions']:4}")
    print(f"Missing parameters:   {missing['parameters']:4}")
    print(f"Missing return values:{missing['returns']:4}")
    print(f"Broken references:    {len(broken):4}")
    print(f"Coverage:             {documented / len(functions):.2%}")
    for error in errors:
        print(error, file=sys.stderr)
    return not errors


if __name__ == "__main__":
    try:
        sys.exit(0 if generate(ROOT) else 1)
    except (ValueError, OSError, ET.ParseError, TemplateError) as error:
        sys.exit(f"SDK reference: {error}")
