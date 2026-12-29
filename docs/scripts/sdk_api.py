"""Read the public C API from Doxygen's index and compound XML files."""

import re
import xml.etree.ElementTree as ET
from collections import defaultdict
from dataclasses import dataclass
from html import escape
from pathlib import Path


@dataclass
class Parameter:
    name: str
    type: str
    description: str
    direction: str | None


@dataclass
class Function:
    name: str
    module: str
    header: str
    signature: str
    return_type: str
    brief: str
    description: str
    parameters: list[Parameter]
    unknown_params: list[str]
    returns: str
    values: dict[str, str]
    examples: list[str]
    sections: dict[str, list[str]]
    see_also: list[str]


def text(element: ET.Element | None) -> str:
    return "" if element is None else "".join(element.itertext()).strip()


def literal(value: str) -> str:
    """Escape prose without changing code listings or Markdown we emit for inline markup."""
    return re.sub(r"([\\`*\[\]])", r"\\\1", escape(value, quote=False))


def prose(element: ET.Element, references: dict[str, str]) -> str:
    """Convert mixed XML content, leaving structured blocks for their own fields."""
    parts = [literal(element.text or "")]
    for child in element:
        tag = child.tag
        value = text(child)
        if tag in {"programlisting", "parameterlist", "simplesect"}:
            pass
        elif tag == "ref" and child.get("refid") in references:
            target = references[child.attrib["refid"]]
            parts.append(f"[{literal(value)}]({target}.md)")
        elif tag in {"ref", "computeroutput"}:
            parts.append(f"`{value}`")
        elif tag == "ulink":
            parts.append(f"[{literal(value)}]({child.attrib['url']})")
        elif tag in {"emphasis", "bold"}:
            mark = "*" if tag == "emphasis" else "**"
            parts.append(mark + prose(child, references) + mark)
        elif tag == "linebreak":
            parts.append("  \n")
        elif tag in {"ndash", "mdash"}:
            parts.append("–" if tag == "ndash" else "—")
        elif tag == "listitem":
            parts.append("\n- " + prose(child, references))
        else:
            body = prose(child, references)
            if body:
                parts.append(body + ("\n\n" if tag == "para" else ""))
        parts.append(literal(child.tail or ""))
    return "".join(parts).strip()


def example(listing: ET.Element) -> str:
    for space in listing.iter("sp"):
        space.text = chr(int(space.get("value", "32")))
    return "\n".join("".join(line.itertext()) for line in listing.findall("codeline"))


def category(header: str) -> str:
    stem = Path(header).stem.removeprefix("rvx_")
    return " ".join(word.upper() if len(word) <= 4 else word.capitalize() for word in stem.split("_"))


def read_function(
    declaration: ET.Element, docs: ET.Element, header: str, module: str, references: dict[str, str]
) -> Function:
    name = declaration.findtext("name")
    params = {}
    values = {}
    for block in docs.iter("parameterlist"):
        for item in block.findall("parameteritem"):
            description = prose(item.find("parameterdescription"), references)
            for key in item.findall("parameternamelist/parametername"):
                if block.get("kind") == "retval":
                    values[text(key)] = description
                elif block.get("kind") == "param":
                    params[text(key)] = (description, key.get("direction"))

    parameters = []
    for arg in declaration.findall("param"):
        arg_type = text(arg.find("type")) + text(arg.find("array"))
        arg_name = arg.findtext("declname") or arg.findtext("defname") or ""
        if arg_type == "void" and not arg_name:
            continue
        description, direction = params.pop(arg_name, ("", None))
        parameters.append(Parameter(arg_name, arg_type, description, direction))

    sections = defaultdict(list)
    see_also = []
    for section in docs.iter("simplesect"):
        kind = section.attrib["kind"]
        if kind == "see":
            # Doxygen coalesces adjacent @see commands into a comma-separated list.
            for target in re.split(r"[,\s]+", text(section)):
                target = target.removesuffix("()")
                if target and target not in see_also:
                    see_also.append(target)
        elif body := prose(section, references):
            sections[kind].append(body)

    result = text(declaration.find("type"))
    args = text(declaration.find("argsstring"))
    return Function(
        name=name,
        module=module,
        header=header,
        return_type=result,
        signature=f"{result} {name}{args}",
        brief=prose(docs.find("briefdescription"), references),
        description=prose(docs.find("detaileddescription"), references),
        parameters=parameters,
        unknown_params=sorted(params),
        returns="\n\n".join(sections.pop("return", [])),
        values=values,
        examples=[example(item) for item in docs.iter("programlisting")],
        sections=dict(sections),
        see_also=see_also,
    )


def has_docs(member: ET.Element) -> bool:
    return bool(text(member.find("briefdescription")) or text(member.find("detaileddescription")))


def read_api(root: Path) -> tuple[int, list[Function]]:
    """Use header membership, never documentation availability, to select public names."""
    xml = root / "docs/build/doxygen/xml"
    include = Path("sdk/include")
    headers = {p.relative_to(root) for p in (root / include).rglob("*.h")}
    config = ET.parse(xml / "Doxyfile.xml")
    for option in ("EXTRACT_ALL", "EXTRACT_STATIC"):
        if config.findtext(f"option[@id='{option}']/value") != "YES":
            raise ValueError(f"Incomplete API inventory: Doxygen must enable {option}")

    seen = set()
    public = defaultdict(list)
    members = {}
    groups = {}
    sources = {}
    references = {}
    for entry in ET.parse(xml / "index.xml").findall("compound"):
        if entry.get("kind") not in {"file", "group"}:
            continue
        compound = ET.parse(xml / (entry.attrib["refid"] + ".xml")).find("compounddef")
        group = compound.get("kind") == "group"
        path = None if group else Path(compound.find("location").attrib["file"])
        for member in compound.findall("sectiondef/memberdef[@kind='function']"):
            ref = member.attrib["id"]
            members[ref] = member
            if group:
                groups[ref] = compound.findtext("title") or compound.findtext("compoundname")
            elif path.suffix == ".c" and member.get("static") == "no":
                sources[member.findtext("name")] = member

        if path not in headers:
            continue
        seen.add(path)
        # Compare index and compound records, including references into Doxygen groups.
        indexed = {m.attrib["refid"]: m.findtext("name") for m in entry.findall("member[@kind='function']")}
        declared = {
            m.get("id") or m.get("refid"): m.findtext("name")
            for m in compound.findall("sectiondef/*[@kind='function']")
        }
        if indexed != declared:
            raise ValueError(f"Incomplete API inventory for {path}: Doxygen index and declarations disagree")
        for ref, name in indexed.items():
            public[name].append((str(path.relative_to(include)), ref))
            references[ref] = name

    if headers != seen or not public:
        missing = ", ".join(map(str, sorted(headers - seen)))
        raise ValueError(f"Empty or incomplete public API inventory. Missing headers: {missing or 'none'}")

    # References written in .c files can point at the definition's ID.
    for name, member in sources.items():
        if name in public:
            references[member.attrib["id"]] = name

    functions = []
    for name, entries in sorted(public.items()):
        entries.sort()
        if not name.isidentifier() or name == "index" or any(ref not in members for _, ref in entries):
            raise ValueError(f"Invalid or missing function declaration: {name}")
        # Prefer the documented declaration. Doxygen normally copies definition
        # documentation to it, but can keep a separate file member for the body.
        header, ref = max(entries, key=lambda e: has_docs(members[e[1]]))
        declaration = members[ref]
        docs = declaration
        if not has_docs(docs) and name in sources:
            docs = sources[name]
        module = next((groups[r] for _, r in entries if r in groups), category(header))
        functions.append(read_function(declaration, docs, header, module, references))
    return len(headers), functions
