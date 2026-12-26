# RVX Documentation Guidelines

## Scope and Consistency

- Review the current working tree, including uncommitted edits, before making changes.
- Follow the terminology, structure, and formatting of related RVX documentation. Check `docs/mkdocs.yml` for navigation and supported Markdown extensions.
- Keep each page focused on its purpose. Link to existing explanations and procedures instead of repeating them.

## Writing Style

- Write in clear, idiomatic English. Prefer active voice, present tense, and short paragraphs.
- Assume basic digital design knowledge. Explain RISC-V and RVX concepts when readers need them to understand the implementation.
- Describe hardware behavior directly in reference material. Avoid unnecessary second-person pronouns. Use direct instructions in procedural guides.
- Avoid conversational filler, promotional claims, and unnecessary adjectives.

## Formatting

- Use descriptive headings and tables where they make comparisons or lookups easier. Use lists, bold text, and callouts sparingly.
- Use inline code for module and instance names, parameters, signals, registers, memory addresses, file paths, and commands.
- Use relative paths for internal links and images. Follow existing conventions for links to repository source files.

## Technical Accuracy

- Treat the current RTL as the primary source for hardware behavior. Verify names, hierarchy, parameter defaults and constraints, interfaces, address decoding, register behavior, reset values, and interrupt routing as applicable.
- Check software and integration claims against the SDK, bootloader, build scripts, and FPGA designs as relevant. Distinguish configuration defaults from supported options and simulation behavior from hardware behavior.
- Flag discrepancies among the implementation, diagrams, examples, and documentation. Do not present planned features as implemented.

## Review and Validation

- Preserve intentional edits and well-written passages. Distinguish technical corrections from stylistic suggestions and review changes in the context of the full document.
- Check Markdown formatting, internal links, image paths, and navigation. Build the documentation when possible and report any checks that could not be completed.
- Review the final diff for unrelated changes. Leave RTL, SDK, and unrelated files untouched unless explicitly requested.
