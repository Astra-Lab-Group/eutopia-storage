# eutopia-storage

English | [中文](index.zh.md)

Four components that keep what outlives one operation.

| Component | Contract |
|:--|:--|
| `eutopia-storage` | [Storage](storage.md) |
| `eutopia-spill` | [Spill](spill.md) |
| `eutopia-attachment` | [Attachment](attachment.md) |
| `eutopia-workspace` | [Workspace](workspace.md) |

**The hub performs no I/O.** A backend owns the medium; a domain owns the meaning. A consumer
names a domain and never a backend, which is what lets a deployment change medium without a
consumer learning about it.

The design this implements is [Eutopia's architecture](https://github.com/Astra-Lab-Group/eutopia).
