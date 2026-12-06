# eutopia-storage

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

## 中文
# eutopia-storage（中文）


四个组件，保存比一次操作活得更久的东西。

| 组件 | 契约 |
|:--|:--|
| `eutopia-storage` | [存储](storage.md) |
| `eutopia-spill` | [溢出](spill.md) |
| `eutopia-attachment` | [附件](attachment.md) |
| `eutopia-workspace` | [工作区](workspace.md) |

**枢纽不做任何 I/O。** 后端拥有介质；域拥有语义。消费者点名一个域、从不点名后端——这正是让
部署更换介质时消费者毫无察觉的东西。

本仓库实现的实现在 [Eutopia 的体系结构](https://github.com/Astra-Lab-Group/eutopia)中。
