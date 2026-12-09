# The automation entry point. CI calls `make check`; so does a contributor.
#
# Nothing here installs anything. The toolchain arrives from `guix shell -D -f guix.scm`.

SHELL := /bin/bash

.PHONY: check bilingual contracts invariants site clean

check: bilingual contracts invariants

# Both languages of every document are present and complete.
bilingual:
	python3 scripts/verify-bilingual.py

# Every component this repository ships has a contract document.
contracts:
	python3 scripts/verify-contracts.py

# What the documents say the components do, as assertions against src/.
invariants:
	guile -L src test/invariants.scm

site:
	mkdocs build --clean --strict

clean:
	rm -rf site
