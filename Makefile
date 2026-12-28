# The automation entry point. CI calls `make check`; so does a contributor.
#
# Nothing here installs anything. The toolchain arrives from `guix shell -D -f guix.scm`.

SHELL := bash

.PHONY: check pairing contracts invariants site clean test docs

check: docs test
docs: pairing contracts
test: invariants

# Every document carries both languages, as a pair that is recorded and checked.
pairing:
	python3 scripts/verify-pairing.py

# Every component this repository ships has a contract document.
contracts:
	python3 scripts/verify-contracts.py

# What the documents say the components do, as assertions against src/.
invariants:
	guile -L src -L ../eutopia/src -L ../eutopia-cordis/src test/invariants.scm

site:
	mkdocs build --clean --strict

clean:
	rm -rf site
