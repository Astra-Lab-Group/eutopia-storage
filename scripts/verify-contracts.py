#!/usr/bin/env python3
"""Check that every component this repository ships has a contract document.

A component with no contract is a package with no meaning: an instance document can name it,
and nothing says what naming it does.

    python3 scripts/verify-contracts.py

Exit status: 0 every component is documented, 1 otherwise.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DOCS = ROOT / "docs"

# The components this repository exports. Written once, here.
COMPONENTS = {
    "eutopia-storage": "storage",
    "eutopia-spill": "spill",
    "eutopia-attachment": "attachment",
    "eutopia-workspace": "workspace",
}

DOCUMENTS = sorted(COMPONENTS.values())

failures: list[str] = []
passes = 0


def check(name: str, ok: bool, detail: str = "") -> None:
    global passes
    if ok:
        passes += 1
        print(f"ok   {name}")
    else:
        failures.append(name)
        print(f"FAIL {name}" + (f"\n     {detail}" if detail else ""))


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_every_component_has_a_document() -> None:
    missing = []
    for component, doc in COMPONENTS.items():
        path = DOCS / f"{doc}.md"
        if not path.exists():
            missing.append(f"{component}: no {doc}.md")
        elif component not in read(path) and component not in read(ROOT / "README.md"):
            missing.append(f"{component}: named in neither {doc}.md nor README")
    check("every component is named in a document", not missing, "; ".join(missing))


def test_every_document_has_a_scope() -> None:
    missing = [d for d in DOCUMENTS
               if not re.search(r"^#{2,3} (Scope|范围)$", read(DOCS / f"{d}.md"), re.M)]
    check("every document states its scope", not missing, ", ".join(missing))


def test_scope_states_what_it_excludes() -> None:
    vague = []
    for d in DOCUMENTS:
        text = read(DOCS / f"{d}.md")
        m = re.search(r"^#{2,3} (Scope|范围)\n\n(.*?)(?=\n#{2,4} )", text, re.S | re.M)
        if not m:
            continue
        if not re.search(r"\b(It does not|does not|不)(\s|\b)", m.group(2), re.I):
            vague.append(d)
    check("every scope states what the document does not cover", not vague, ", ".join(vague))


def test_hub_does_no_io() -> None:
    """AGENTS.md rule 1: the hub registers backends and never touches a medium.

    A document that described the hub reading or writing would contradict the boundary the
    repository is built on.
    """
    text = read(DOCS / "storage.md")
    # A sentence about the hub that asserts it reads or writes — excluding the negations,
    # which are the rule itself.
    bad = []
    for sentence in re.split(r"(?<=[.!?])\s+", text):
        if "hub" not in sentence.lower():
            continue
        if not re.search(r"\b(reads?|writes?|opens?)\b", sentence, re.I):
            continue
        if re.search(r"\b(no|not|never|cannot)\b", sentence, re.I):
            continue
        bad.append(sentence.strip()[:80])
    check("the storage hub is not described as performing I/O", not bad, "; ".join(bad[:2]))


def test_membership_is_canonical() -> None:
    """AGENTS.md rule 6: prefix matching is not the test for 'inside'."""
    text = read(DOCS / "workspace.md")
    check("workspace membership is measured after canonicalisation",
          "canonical" in text.lower())


def test_reference_is_not_a_payload() -> None:
    """AGENTS.md rule 4."""
    text = read(DOCS / "attachment.md")
    check("attachments are references rather than embedded bytes",
          "reference" in text.lower() and "digest" in text.lower())


def test_readme_lists_every_component() -> None:
    readme = read(ROOT / "README.md")
    missing = [c for c in COMPONENTS if c not in readme]
    check("the README names every component", not missing, ", ".join(missing))


def test_no_private_topology() -> None:
    pattern = re.compile(r"(astra-lab\.org|nb\.internal|10\.\d+\.\d+\.\d+|192\.168\.|\.kdbx|KeePass)")
    offenders = []
    for path in list(DOCS.glob("*.md")) + [ROOT / "README.md", ROOT / "AGENTS.md"]:
        for i, line in enumerate(read(path).splitlines(), 1):
            if pattern.search(line):
                offenders.append(f"{path.name}:{i}")
    check("committed content names no internal host or credential path",
          not offenders, ", ".join(offenders))


def main() -> int:
    tests = [v for k, v in sorted(globals().items()) if k.startswith("test_")]
    for t in tests:
        t()
    print(f"\npassed: {passes}  failed: {len(failures)}")
    if failures:
        print("\nfailures:")
        for f in failures:
            print(f"  {f}")
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
