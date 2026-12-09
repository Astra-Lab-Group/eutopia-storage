# 存储层

[English](index.md) | 中文

四个组件，保存比一次操作活得更久的东西。

| 组件 | 契约 |
|:--|:--|
| `eutopia-storage` | [存储](storage.md) |
| `eutopia-spill` | [溢出](spill.md) |
| `eutopia-attachment` | [附件](attachment.md) |
| `eutopia-workspace` | [工作区](workspace.md) |

**枢纽不做任何 I/O。** 后端拥有介质；域拥有语义。消费者点名一个域、从不点名后端。

本仓库实现的实现在 [Eutopia 的体系结构](https://github.com/Astra-Lab-Group/eutopia)中。
