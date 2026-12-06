# Workspace

English | [中文](#中文)

The directory a task operates in, and what "inside it" means.

## Scope

This document fixes `eutopia-workspace`: the workspace record, its membership in a session, and
the boundary the word "inside" names. It does not state how a process is confined to that
boundary — that is [Confinement](https://github.com/Astra-Lab-Group/eutopia-execution/blob/master/docs/confinement.md)
— and it does not state what a file tool may write, which is a permission decision.

## A workspace is a named root

**A workspace is a name, an absolute path, and the sessions bound to it.**

```scheme
(workspace-register
  (name "eutopia")
  (path "/workspace/eutopia"))
```

| Field | Meaning |
|:--|:--|
| `name` | How a session, a tool or a human refers to it |
| `path` | An absolute path, resolved when registered |
| `sessions` | Which sessions are bound to it |

**The path is resolved to a canonical form at registration, and that is what "inside" is
measured against.** A path with `..` in it, or one that traverses a symlink out of the root,
would make every later check ambiguous; resolving once means the answer is a fact rather than
a computation repeated per operation.

**A workspace is registered once and referred to by name.** A tool that accepted a raw path
would be a second way to say where a task operates, and the two would disagree exactly when it
mattered.

## What this component supplies, and what it does not decide

**It supplies a canonical path. It does not decide what is inside.**

That distinction is the whole of this section. A workspace is the thing that knows *which*
directory a task operates in; whether a given path is inside it is a question about a policy,
and a policy has one owner.

| Question | Answered by |
|:--|:--|
| Which directory does this task operate in | `eutopia-workspace` |
| What is the canonical form of that directory | `eutopia-workspace`, at registration |
| Is this path inside it, for this session | `eutopia-sandbox-policy` |
| May this operation touch that path | `eutopia-permission` |

**Two definitions of "inside" would be one too many.** If this component decided membership and
the policy decided it too, they would agree until the day one of them learned about symlinks and
the other did not. The failure would appear as a file written where the sandbox said it could
not be, and nobody would be able to say which component was wrong.

**Canonicalisation is this component's contribution to that answer.** A path with `..` in it, or
one that traverses a link out of the root, makes every later comparison ambiguous — so it is
resolved once, at registration, and the policy compares canonical forms. What the comparison
means, and which sibling directories share a prefix, is stated in
[Confinement](https://github.com/Astra-Lab-Group/eutopia-execution/blob/master/docs/confinement.md).

## Membership

**A session is bound to a workspace, and the binding is recorded in the session.**

| Question | Answer |
|:--|:--|
| Can a session be bound to two workspaces | Not at one time; a task operates in one place |
| Can a workspace have many sessions | Yes, and that is ordinary |
| Is the binding durable | Yes — a resumed session returns to its workspace |

**The binding is in the session record, not in this component's memory.** A resumed session
must return to the directory it was working in; a binding held only in memory would make a
resume land somewhere else and look like data loss.

**A workspace that no longer exists is reported when the session resumes.** Not silently
replaced with the current directory: the files the task was working on are gone, and that is a
fact the user needs.

## What a workspace does not do

| Not this component's | Whose |
|:--|:--|
| Confining a process to the root | `eutopia-sandbox` |
| Deciding whether a write is permitted | `eutopia-permission` |
| Enforcing the filesystem constraint | `eutopia-sandbox` |
| Listing the files in it | The file tool |

**This component names the boundary; it does not enforce it.** That separation is what lets one
answer serve several enforcers — a file tool writing a path, a terminal running a command, and a
program-to-tool executor all resolve "inside the workspace" here and enforce it in their own
dialect.

## Several workspaces

**An instance may have several registered workspaces; a session is bound to one at a time.**

**Switching is an operation with a record.** A session that moved from one workspace to another
has done something a reader may need to explain, so the move appears in the session's record
rather than being a change of a variable.

**A workspace is not a security boundary between users.** Two workspaces in one instance are a
way to keep two tasks apart; they are not a claim that one workspace's content is hidden from
a process that can read the other.

## What this component guarantees

| Guarantee | Consequence |
|:--|:--|
| The root is canonical at registration | "Inside" is a fact, not a computation repeated per operation |
| The root is canonical, and only canonical | The policy compares one form, so a link out cannot slip past a string comparison |
| The binding is in the session record | A resumed session returns to its own directory |
| A missing workspace is reported | A resume does not silently land somewhere else |
| The component names the boundary only | One answer serves every enforcer |

## 中文

### 一个任务操作的目录，以及「在它之内」意味着什么

#### 范围

本文固定 `eutopia-workspace`：工作区记录、它在会话中的隶属关系、以及「之内」这个词所命名的
边界。它不陈述一个进程如何被约束在那条边界里——那是
[约束](https://github.com/Astra-Lab-Group/eutopia-execution/blob/master/docs/confinement.zh.md)
——它也不陈述一个文件工具可以写什么，那是一次权限判定。

#### 一个工作区是一个具名的根

**一个工作区是一个名字、一个绝对路径、以及绑定到它的会话。**

```scheme
(workspace-register
  (name "eutopia")
  (path "/workspace/eutopia"))
```

| 字段 | 含义 |
|:--|:--|
| `name` | 一个会话、一个工具或一个人如何指称它 |
| `path` | 一个绝对路径，在登记时解析 |
| `sessions` | 哪些会话绑定到它 |

**路径在登记时被解析到一个规范形式，而「之内」正是相对它来度量。** 一个含有 `..` 的路径，
或一个穿越符号链接走出根的路径，会让之后每一次检查都变得含糊；解析一次意味着答案是一个
事实，而不是每次操作重复一遍的计算。

**一个工作区被登记一次、按名字指称。** 一个接受裸路径的工具，会是第二种「说任务在哪里操作」
的方式，而两者会在最要命的时候产生分歧。

#### 本组件提供什么，不决定什么

**它提供一个规范路径。它不决定什么在之内。**

这个区分是本节的全部。一个工作区是知道*哪个*目录被一个任务操作的那个东西；一条给定路径是否
在它之内，是一个关于策略的问题，而策略只有一个主人。

| 问题 | 由谁回答 |
|:--|:--|
| 这个任务在哪个目录里操作 | `eutopia-workspace` |
| 那个目录的规范形式是什么 | `eutopia-workspace`，在登记时 |
| 对这次会话而言，这条路径在它之内吗 | `eutopia-sandbox-policy` |
| 这次操作可以触碰那条路径吗 | `eutopia-permission` |

**两个「之内」的定义会多出一个。** 如果本组件判定隶属、策略也判定隶属，它们会一直一致，直到
某天其中一个学会了符号链接而另一个没有。那个失败会表现为：一个文件被写到沙箱说不能写的地方，
而没有人能说出是哪个组件错了。

**规范化是本组件对那个答案的贡献。** 一条含有 `..` 的路径，或一条穿越链接走出根的路径，会让
之后每一次比较都含糊——所以它在登记时被解析一次，由策略比较规范形式。比较意味着什么、
哪些同级目录共享前缀，陈述在
[约束](https://github.com/Astra-Lab-Group/eutopia-execution/blob/master/docs/confinement.zh.md)中。

#### 隶属

**一个会话被绑定到一个工作区，而绑定被记录在会话里。**

| 问题 | 答案 |
|:--|:--|
| 一个会话可以同时绑定两个工作区吗 | 同一时刻不行；一个任务在一个地方操作 |
| 一个工作区可以有很多会话吗 | 可以，那是寻常的 |
| 绑定是持久的吗 | 是——恢复的会话回到它的工作区 |

**绑定在会话记录里，不在本组件的内存里。** 一个恢复的会话必须回到它原本工作的目录；只存在
于内存里的绑定会让恢复落在别处，看起来像数据丢失。

**一个不再存在的工作区在会话恢复时被报告。** 不会静默地替换为当前目录：任务正在处理的文件
已经不在了，而这是一个用户需要知道的事实。

#### 一个工作区不做什么

| 不属于本组件 | 属于 |
|:--|:--|
| 把进程约束到根 | `eutopia-sandbox` |
| 判定一次写入是否被允许 | `eutopia-permission` |
| 执行文件系统约束 | `eutopia-sandbox` |
| 列出它里面的文件 | 文件工具 |

**本组件命名边界；它不执行它。** 这个分离正是让一个答案服务于多个执行者的东西——一个写路径
的文件工具、一个跑命令的终端、一个程序化工具执行器，都在这里解析「工作区之内」，并各自以自己
的方言执行。

#### 多个工作区

**一个实例可以登记多个工作区；一个会话在同一时刻绑定到其中一个。**

**切换是一个有记录的操作。** 一个从一个工作区移到另一个的会话，做了一件读者可能需要解释的事，
因此这次移动出现在会话的记录里，而不是一个变量的改变。

**一个工作区不是用户之间的安全边界。** 一个实例里的两个工作区，是一种把两个任务分开的方式；
它们不是在声称一个工作区的内容对一个能读另一个的进程是隐藏的。

#### 本组件保证什么

| 保证 | 后果 |
|:--|:--|
| 根在登记时是规范的 | 「之内」是一个事实，而不是每次操作重复一遍的计算 |
| 根是规范的，且只有规范形式 | 策略只比较一种形式，指向外面的链接无法溜过一次字符串比较 |
| 绑定在会话记录里 | 恢复的会话回到它自己的目录 |
| 缺失的工作区被报告 | 恢复不会静默地落在别处 |
| 组件只命名边界 | 一个答案服务于每一个执行者 |
