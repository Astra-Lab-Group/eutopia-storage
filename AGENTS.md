# Working agreement

Read this before changing anything in this repository. It states what must stay true, not how
to do a task.

## What this repository is

The storage layer of Eutopia: four components that keep what outlives one operation. The
contracts are the deliverable until `PLAN` says otherwise; a change that adds source before
its contract is reviewed is rejected.

The design this implements is [Eutopia's architecture](https://github.com/Astra-Lab-Group/eutopia).
Where this repository and that document disagree about a boundary, the architecture wins and
the disagreement is a bug in this repository.

## Hard rules

1. **The hub performs no I/O.** A backend owns the medium; a domain owns the meaning. A hub
   that could read would become a second place a medium is chosen.
2. **A consumer names a domain, never a backend.** That is what lets a deployment change
   medium without a consumer learning about it.
3. **A write is atomic.** A reader sees the old value or the new one, never a partial record.
   A medium that cannot do this is not a usable backend.
4. **A reference is not a payload.** Messages carry attachment references; content lives in
   storage. A transcript that embedded bytes grows without bound.
5. **Identity is a digest, not a name.** Renaming a file does not create a second object.
6. **"Inside the workspace" is measured after canonicalisation.** Prefix matching on a string
   admits `/workspace/x-old` and a symlink out; both must be outside.
7. **`master` receives nothing but merges.** Work on `feature/<topic>`, merge into
   `development`, reach `master` through a pull request.
8. **No private topology in committed content.**

## Document rules

- Type first: reference states *what*, explanation states *why*, how-to states *steps*.
- Each document has a scope section stating what it fixes and at what granularity.
- Links, never copies. Two copies of one rule is a sync bug waiting.
- Mermaid for diagrams, never ASCII art.

## Commits

- Signed (`commit.gpgsign` is set repository-locally; the identity is in `AGENTS.local.md`).
- One subject per commit. The message states what became true, not what was edited.
