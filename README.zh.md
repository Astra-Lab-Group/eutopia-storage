# Eutopia 存储层

[English](README.md) | 中文

## 这个仓库是什么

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
| [存储](docs/storage.zh.md) | 后端登记表，以及一个域在其上增加了什么 |
| [溢出](docs/spill.zh.md) | 当一个值离开上下文，以及调用者拿回什么 |
| [附件](docs/attachment.zh.md) | 准入、身份，以及附着内容的寿命 |
| [工作区](docs/workspace.zh.md) | 一个工作区是什么，以及「之内」意味着什么 |

## 依据

本仓库实现的实现在 [Eutopia 的体系结构](https://github.com/Astra-Lab-Group/eutopia)中。
本仓库陈述组件的契约；两者不一致时，以体系结构为准。

## 构建与检查

```
guix shell -D -f guix.scm -- make check
```

## 许可证

AGPL-3.0-or-later，见 [LICENSE](LICENSE)。
