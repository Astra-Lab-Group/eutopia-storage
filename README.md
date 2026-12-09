# eutopia-storage

English | [中文](README.zh.md)

Durable state: named storage domains, values too large for a context, attachments, and the
workspace a task operates in.

## What this repository is

Four components that keep what outlives one operation:

| Component | Responsibility |
|:--|:--|
| `eutopia-storage` | A registry of named backends, and the seam a consumer reaches one through |
| `eutopia-spill` | Moves a value that will not fit into a context, and keeps a handle to it |
| `eutopia-attachment` | Content carried with a message, and where it lives |
| `eutopia-workspace` | The directory a task operates in, and the files it may see |

**The hub performs no I/O.** A backend owns the medium; a data form owns the meaning. The
component that registers backends does not itself read or write one, which is what lets a
deployment choose a medium without changing a consumer.

## Read in this order

| Document | States |
|:--|:--|
| [Storage](docs/storage.md) | The backend registry, and what a domain adds to it |
| [Spill](docs/spill.md) | When a value leaves the context, and what the caller gets back |
| [Attachment](docs/attachment.md) | Admission, identity, and the lifetime of attached content |
| [Workspace](docs/workspace.md) | What a workspace is, and what "inside" means |

## Ground

The design this repository implements is in
[Eutopia's architecture](https://github.com/Astra-Lab-Group/eutopia), at the layer and
boundary level. This repository states the components' contracts; where the two disagree, the
architecture is what the components are written against.

## Build and check

```
guix shell -D -f guix.scm -- make check
```

## Licence

AGPL-3.0-or-later. See [LICENSE](LICENSE).
