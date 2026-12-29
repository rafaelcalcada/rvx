"""Exercise the real Doxygen configuration, generator and templates in a disposable SDK."""

import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
from pathlib import Path

from generate_sdk_reference import ROOT, generate
from sdk_api import read_api

HEADER = """
/** @defgroup events Device Events */
#if __riscv_xlen == 32
/** @brief Reset the event counter.
 * @ingroup events
 * @see collect()
 */
static inline __attribute__((always_inline)) void reset(void) {}
#else
void other_architecture(void);
#endif
const char **collect(const char **names, unsigned data[4],
                     void (*callback)(int code, void *ctx));
"""
SOURCE = """
#include "rvx_events.h"
static int helper(void) { return 1; }
/** @brief A documented implementation detail. */
void internal(void) {}
/**
 * @brief Collect [events] & notify the caller.
 * @details Call @ref reset before starting.
 * @param[in] names List of names.
 * @param[out] data Result of A | B.
 * @param[in,out] callback Called on completion.
 * @retval NULL No events.
 * @retval other Matching names.
 * @pre Connect the device.
 * @post The counter advances.
 * @note Results expire.
 * @warning Avoid reentry.
 * @code
 * if (ready)
 *   collect(names, data, notify);
 * @endcode
 * @code
 * reset();
 * @endcode
 * @see reset
 */
const char **collect(const char **names, unsigned data[4],
                     void (*callback)(int code, void *ctx)) { return names; }
"""
BASE = "/** @brief Start the controller. */\nvoid start(void);\n"


class ReferenceTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.docs = self.root / "docs"
        self.header = self.root / "sdk/include/rvx_events.h"
        self.source = self.root / "sdk/source/events.c"
        self.xml = self.docs / "build/doxygen/xml"
        self.out = self.docs / "source/sdk/reference"
        (self.docs / "build").mkdir(parents=True)
        self.header.parent.mkdir(parents=True)
        self.source.parent.mkdir()
        self.header.write_text(BASE)
        self.source.write_text("")
        shutil.copytree(ROOT / "docs/templates", self.docs / "templates")
        shutil.copy(ROOT / "docs/Doxyfile", self.docs)

    def extract(self):
        subprocess.run(["doxygen", "docs/Doxyfile"], cwd=self.root, check=True)

    def run_generator(self, success=True):
        self.extract()
        log = StringIO()
        with redirect_stdout(log), redirect_stderr(log):
            self.assertEqual(generate(self.root), success, log.getvalue())
        return log.getvalue()

    def pages(self):
        return {p.stem: p.read_text() for p in self.out.glob("*.md")}

    def test_public_api_and_implementation_docs(self):
        self.header.write_text(HEADER)
        self.source.write_text(SOURCE)
        self.assertIn("100.00%", self.run_generator())
        pages = self.pages()
        self.assertEqual(set(pages), {"index", "collect", "reset"})
        self.assertIn("[Device Events](index.md#device-events)", pages["reset"])
        self.assertIn("Nothing.", pages["reset"])
        self.assertNotIn("## Parameters", pages["reset"])
        self.assertNotIn("## Example", pages["reset"])
        self.assertIn("[collect()](collect.md)", pages["reset"])
        page = pages["collect"]
        self.assertIn("#include <rvx_events.h>", page)
        self.assertIn(r"Collect \[events\] &amp; notify", page)
        self.assertIn(r"Result of A \| B.", page)
        self.assertIn("[reset](reset.md)", page)
        self.assertIn("[reset()](reset.md)", page)
        self.assertIn("`NULL` — No events.", page)
        self.assertIn("`other` — Matching names.", page)
        self.assertIn("if (ready)\n  collect(names, data, notify);", page)
        self.assertIn("## Examples", page)
        self.assertIn("`data` (out)", page)
        self.assertIn("`callback` (in/out)", page)
        self.assertIn("!!! warning\n    Avoid reentry.", page)
        self.assertIn("## Notes\n\nResults expire.", page)
        self.assertIn("## Preconditions\n\nConnect", page)
        self.assertIn("## Postconditions\n\nThe counter", page)
        _, functions = read_api(self.root)
        function = functions[0]
        self.assertEqual(function.return_type, "const char **")
        self.assertEqual([p.direction for p in function.parameters], ["in", "out", "inout"])
        self.assertEqual(
            [p.type.replace(" ", "") for p in function.parameters],
            ["constchar**", "unsigned[4]", "void(*)(intcode,void*ctx)"],
        )
        self.assertEqual(function.examples[1], "reset();")

    def test_add_rename_delete_and_sort(self):
        self.run_generator()
        extra = self.header.parent / "drivers/rvx_adc.h"
        extra.parent.mkdir()
        extra.write_text(BASE.replace("start", "read_adc"))
        self.header.write_text(BASE + BASE.replace("start", "abort_event"))
        self.run_generator()
        index = self.pages()["index"]
        self.assertIn("## ADC", index)
        self.assertIn("#include <drivers/rvx_adc.h>", self.pages()["read_adc"])
        self.assertLess(index.index("abort_event()"), index.index("start()"))
        other = self.out.parent / "architecture.md"
        other.write_text("hand-written")
        extra.unlink()
        self.header.write_text(BASE.replace("start", "begin"))
        self.run_generator()
        self.assertEqual(set(self.pages()), {"index", "begin"})
        self.assertNotIn("ADC", self.pages()["index"])
        self.assertEqual(other.read_text(), "hand-written")

    def test_attributes_and_return_description(self):
        self.header.write_text("""
/** @brief Get a value.
 * @param[in] input Pointer to the value.
 * @return The value, or zero when @p input is null.
 */
RVX_WEAK unsigned get_value(const unsigned *input);
""")
        self.run_generator()
        page = self.pages()["get_value"]
        self.assertIn("unsigned get_value(const unsigned *input);", page)
        self.assertIn("`unsigned` — The value, or zero when `input` is null.", page)
        self.assertNotIn("RVX_WEAK", page)

    def test_duplicate_declarations(self):
        self.header.with_name("other.h").write_text("void start(void);")
        self.run_generator()
        self.assertEqual(set(self.pages()), {"index", "start"})
        self.assertEqual(self.pages()["index"].count("(start.md)"), 1)

    def test_templates_and_determinism(self):
        self.header.write_text(BASE + BASE.replace("start", "stop"))
        self.run_generator()
        first = self.pages()
        self.run_generator()
        self.assertEqual(first, self.pages())
        for template in (self.docs / "templates").glob("*.j2"):
            with template.open("a") as out:
                out.write("\nTemplate change\n")
        self.run_generator()
        for name, body in self.pages().items():
            self.assertEqual(body, first[name] + "\nTemplate change\n")

    def test_reject_incomplete_docs(self):
        cases = [
            ("void added(void);", "missing description"),
            ("/** @brief TODO */\nvoid added(void);", "missing description"),
            ("/** @brief Set a value. */\nvoid added(int value);", "missing @param value"),
            ("/** @brief Check status. */\nint added(void);", "missing @return"),
            ("/** @brief Read status.\n * @see missing */\nvoid added(void);", "missing.md"),
        ]
        for declaration, error in cases:
            with self.subTest(declaration=declaration):
                self.header.write_text(BASE + declaration)
                self.assertIn(error, self.run_generator(False))
                self.assertFalse(self.out.exists())

    def test_reject_mismatched_names(self):
        self.header.write_text(
            BASE + "/** @brief Set a value.\n * @param wrong A value. */\nvoid added(int value);"
        )
        result = subprocess.run(
            ["doxygen", "docs/Doxyfile"], cwd=self.root, capture_output=True, text=True, check=False
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("wrong", result.stderr)

    def test_reject_empty_or_incomplete_inventory(self):
        self.header.write_text("#define CONSTANT 1\n")
        self.extract()
        with self.assertRaisesRegex(ValueError, "inventory"):
            read_api(self.root)
        self.header.write_text(BASE)
        self.extract()
        extra = self.header.with_name("extra.h")
        extra.write_text("void missing(void);")
        with self.assertRaisesRegex(ValueError, "extra.h"):
            read_api(self.root)
        extra.unlink()
        tree = ET.parse(self.xml / "index.xml")
        entry = tree.find("compound[@kind='file'][member]")
        entry.remove(entry.find("member"))
        tree.write(self.xml / "index.xml")
        with self.assertRaisesRegex(ValueError, "disagree"):
            read_api(self.root)

    def test_reject_broken_templates(self):
        template = self.docs / "templates/index.md.j2"
        original = template.read_text()
        for modified in (
            original.replace("{{ function.name }}.md", "extra.md"),
            original.replace("</div>", "- [start()](start.md)\n\n</div>"),
            original.replace("#{{ module | anchor }}", "#bad"),
        ):
            with self.subTest(template=modified):
                template.write_text(modified)
                self.assertIn("link" if "#bad" in modified else "entry", self.run_generator(False))

    def test_reject_symlinked_output(self):
        self.extract()
        self.out.parent.mkdir(parents=True)
        self.out.symlink_to(self.header.parent, target_is_directory=True)
        with self.assertRaisesRegex(ValueError, "symlink"):
            generate(self.root)
