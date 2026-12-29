# Building the RVX documentation

Use GNU Make, Doxygen (tested with 1.9.8) and Python 3.12. Run the following commands at the root of a fresh RVX checkout. The build uses Zensical with the existing `docs/mkdocs.yml` configuration.

```sh
sudo apt-get install doxygen make python3-venv
git submodule update --init -- sdk
python3 -m venv docs/build/venv
. docs/build/venv/bin/activate
python3 -m pip install -r docs/requirements.txt
make docs-check docs
```

| Command | Result |
| --- | --- |
| `make docs-reference` | Run Doxygen, render the SDK reference and enforce full documentation coverage. |
| `make docs-check` | Regenerate the reference and run the generator tests on temporary SDKs. |
| `make docs` | Regenerate the reference, build the full site in strict mode and check links and search entries. |
| `make docs-serve` | Regenerate the reference and preview the site at `http://localhost:8000/`. |
| `make docs-clean` | Remove the extracted XML, generated reference, Zensical cache and built site. |

Make initializes the SDK submodule if absent. Once the pinned SDK and dependencies are available, the build runs offline. While previewing, run `make docs-reference` in another terminal after changing C comments or templates. Zensical watches the resulting Markdown.

## Documenting a function

Declare the function in a public header under `sdk/include/`. Put one Doxygen block above its definition in `sdk/source/` or immediately above an inline definition in the header. See `sdk/source/rvx_i2c.c` and `sdk/include/rvx_uart.h`.

- Explain the operation, units, side effects and limits in `@brief` and any additional paragraphs.
- Describe every named parameter with `@param[in]`, `@param[out]` or `@param[in,out]`. For a non-void result, use `@return` or one `@retval` per value.
- Use `@code` and `@endcode` for short C examples. Document constraints with `@pre`, `@post`, `@note` or `@warning`.
- Use `@see` with comma-separated public function names and `@ref` for inline references. Use a Doxygen group to override the category derived from the header name.

`docs/Doxyfile` extracts all declarations for the RV32 configuration, including undocumented and static functions. Adjust `PREDEFINED` if a new build flag guards a public API. The generator checks the XML index against the public headers and compound records. A C file can supply documentation but cannot add a public name. Missing documentation, invalid references or an incomplete inventory fail the build.

## Customizing the reference

Edit `docs/templates/index.md.j2` for category cards and `docs/templates/function.md.j2` for the layout of all function pages. The templates receive a sorted `functions` list or a single `function` as defined in `docs/scripts/sdk_api.py`. Keep the relative links and matching category anchors. Run `make docs-check docs` to verify the result.

The architecture page is maintained in `docs/source/sdk/architecture.md`. The generator owns all Markdown files in `docs/source/sdk/reference/` and removes obsolete pages there. Leave generated files and `docs/build/doxygen/` out of commits.

## Updating the SDK revision

Review and commit SDK changes in the SDK repository first. Once that revision is available from the SDK remote, check out the agreed commit in `sdk/`, run `make docs-check docs` and stage the submodule pointer with `git add sdk` in RVX. If the SDK change was squash-merged, use the resulting commit. CI checks out the pinned revision. Pull requests validate the site. Pushes to `main` and manual workflow runs also deploy through GitHub Pages.
