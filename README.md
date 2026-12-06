# eutopia-storage

English | [中文](#中文)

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

## 中文



# eutopia-storage（中文）

## 这是什么

四个组件，保存比一次操作活得更久的东西：

| 组件 | 职责 |
|:--|:--|
| `eutopia-storage` | 具名后端的登记表，以及消费者借以抵达某个后端的接缝 |
| `eutopia-spill` | 把一个放不进上下文的值移出去，并保留一个指向它的句柄 |
| `eutopia-attachment` | 随消息携带的内容，以及它住在哪里 |
| `eutopia-workspace` | 一个任务操作的目录，以及它能看见的文件 |

**这个枢纽不做任何 I/O。** 后端拥有介质；数据形态拥有语义。登记后端的那个组件本身不读写
任何一个后端——这正是让部署可以在不改变消费者的情况下选择介质的性质。

## 按这个顺序读

| 文档 | 陈述什么 |
|:--|:--|
| [存储](docs/storage.md#中文) | 后端登记表，以及一个域在其上增加了什么 |
| [溢出](docs/spill.md#中文) | 当一个值离开上下文，以及调用者拿回什么 |
| [附件](docs/attachment.md#中文) | 准入、身份，以及附着内容的寿命 |
| [工作区](docs/workspace.md#中文) | 一个工作区是什么，以及「之内」意味着什么 |

## 依据

本仓库实现的实现在 [Eutopia 的体系结构](https://github.com/Astra-Lab-Group/eutopia)中。
本仓库陈述组件的契约；两者不一致时，以体系结构为准。

## 构建与检查

```
guix shell -D -f guix.scm -- make check
```

## 许可证

AGPL-3.0-or-later，见 [LICENSE](LICENSE)。
