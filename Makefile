# SPDX-License-Identifier: MIT
# Copyright (c) 2020-2026 RVX Project Contributors

.PHONY: docs docs-reference docs-check docs-serve docs-clean

docs: docs-reference
	zensical build --clean --strict --config-file docs/mkdocs.yml
	python3 docs/scripts/check_sdk_site.py

docs-reference:
	@test -d sdk/include || git submodule update --init -- sdk
	mkdir -p docs/build
	doxygen docs/Doxyfile
	python3 docs/scripts/generate_sdk_reference.py

docs-check: docs-reference
	PYTHONPATH=docs/scripts python3 -m unittest discover -s docs/scripts/tests -v

docs-serve: docs-reference
	zensical serve --config-file docs/mkdocs.yml

docs-clean:
	$(RM) -r docs/build/doxygen docs/source/sdk/reference docs/site docs/.cache
