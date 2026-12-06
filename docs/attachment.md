# Attachment

English | [中文](#中文)

Content carried with a message: how it is admitted, how it is identified, and how long it lives.

## Scope

This document fixes `eutopia-attachment`: admission, identity, and lifetime. It does not define
an interface that presents an attachment — that is a shell's — and it does not decide when a
message is compacted, which is in
[Session](https://github.com/Astra-Lab-Group/eutopia/blob/master/docs/session.md).

## An attachment is a reference, not a payload

**A message carries a reference; the content lives in storage.**

| Layer | Holds |
|:--|:--|
| The message | A reference: an identifier, a media type, a size |
| Attachment storage | The bytes |
| The model request | The bytes of the ones the model is given |

**A transcript that embedded the bytes would grow without bound.** Every turn would carry
every image again, and compaction would have nothing to remove that a reader did not need.

**A reference is what compaction can drop.** The message keeps its structure; the reference
survives; whether the model receives the content on a later turn is decided per request.

## Admission

**Content is admitted before it is referenced.** Admission checks the media type, the size,
and whether the harness can do anything with it.

| Check | Failure |
|:--|:--|
| Media type declared and recognised | Refused, naming the type |
| Size within the configured limit | Refused, naming the limit and the actual size |
| Content matches its declared type | Refused — a mismatch is not a warning |

**The third check is the one that matters.** A file declared as an image but containing
something else is either a mistake or an attempt; in both cases the harness must not pass it
on. Trusting the declared type is how a validator becomes a bypass.

**An admission limit is per attachment and per request.** One limit lets a caller send a
thousand small files past a check designed for one large one.

## Identity, and why identical content is still two objects

**An attachment is identified by a content digest, and the digest is not a storage key.**

A digest answers one question: are these the bytes the sender meant to send. It is checked on
admission and on read, and a mismatch is an error.

**Two messages carrying identical bytes carry two attachments.** The temptation is to store
one object and point both at it, and it fails on the next line of this contract:

| If content were deduplicated | Then |
|:--|:--|
| Two attachments share one object | Their lifetimes are no longer independent |
| One message is removed | The object cannot be freed while the other points at it |
| So the system needs a reference count | And every removal must decrement it exactly once |

**A reference count is the complexity this contract exists to avoid.** The section below says
compaction does not decrement a count, because a message is one reference among several and
counting them is how an attachment vanishes while a message still names it. Deduplication
makes that count mandatory.

**Storage is cheap; a lifetime bug is not.** Two copies of an image cost bytes. One shared
object with a miscounted reference costs a message that points at nothing, and the model
cannot tell that from an attachment that was never there.

**The digest still earns its place.** It detects a truncated upload, a mis-declared media type,
and a corrupted read — all before the content reaches a model.

## Lifetime

**An attachment lives as long as the session that references it, and no shorter.**

| Event | What happens to the content |
|:--|:--|
| A message referencing it is compacted away | The attachment stays; another message may reference it |
| The session ends | Retention policy decides, and it is a deployment setting |
| Every reference is gone | The content becomes a candidate for collection |

**Nothing is reference-counted, because nothing is shared.** Compaction removes a *message*;
the attachments that message named remain addressable by their own identifiers until retention
policy collects them. A count would exist only to serve deduplication, which the section above
declines.

**Collection never removes content a live reference names.** That is the whole of the
guarantee: a dangling reference is the failure mode this component exists to prevent.

## What an attachment is not

| Not an attachment | Whose |
|:--|:--|
| A spilled tool result | `eutopia-spill` — the value is in the context's history, reachable by handle |
| A file in the workspace | `eutopia-workspace` — it is on disk, named by path |
| A credential | `eutopia-credentials` — a value nobody must log |

**The distinction is lifetime and reachability.** A workspace file changes under the model's
feet; an attachment is immutable content a message carried. Conflating them means a message's
meaning changes when someone edits a file.

## What this component guarantees

| Guarantee | Contradiction it prevents |
|:--|:--|
| A message carries a reference | A transcript that grows by every attachment, every turn |
| Content is admitted before it is referenced | A validator that passes anything declared as an image |
| Identity is a digest | The same image stored many times under different names |
| Compaction does not delete content | A live message pointing at a vanished attachment |
| Collection respects references | A dangling reference the model cannot resolve |

## 中文

### 随消息携带的内容：如何被准入、如何被识别、以及它活多久

#### 范围

本文固定 `eutopia-attachment`：准入、身份与寿命。它不定义呈现附件的界面——那是某个外壳的
职责；它也不决定一条消息何时被压缩，那在
[会话](https://github.com/Astra-Lab-Group/eutopia/blob/master/docs/session.zh.md)中。

#### 附件是一个引用，不是一个载荷

**消息携带一个引用；内容住在存储里。**

| 层 | 持有 |
|:--|:--|
| 消息 | 一个引用：标识符、媒体类型、大小 |
| 附件存储 | 字节 |
| 模型请求 | 模型被给予的那些字节 |

**一段内嵌了字节的转写会无界增长。** 每一个轮次都会再次携带每一张图片，而压缩将没有任何
读者不需要的东西可以移除。

**引用才是压缩可以丢弃的东西。** 消息保住它的结构；引用存续；模型在之后的轮次是否收到内容，
按请求决定。

#### 准入

**内容在被引用之前被准入。** 准入检查媒体类型、大小、以及 harness 是否能对它做任何事。

| 检查 | 失败时 |
|:--|:--|
| 媒体类型被声明且被认出 | 拒绝，点名那个类型 |
| 大小在配置的上限之内 | 拒绝，点名上限与实际大小 |
| 内容与它声明的类型相符 | 拒绝——不相符不是一个警告 |

**第三项检查才是要紧的。** 一个声明为图片、却装着别的东西的文件，要么是一个失误，要么是
一次尝试；两种情况下 harness 都不能把它传下去。信任声明的类型，正是验证器变成绕过通道的方式。

**准入上限按附件、也按请求。** 只有一个上限，会让一个调用者用上千个小文件绕过为「一个大
文件」设计的检查。

#### 身份，以及为什么相同内容仍然是两个对象

**一个附件由内容摘要识别，而摘要不是存储键。**

摘要在回答一个问题：这些字节是不是发送者想发的那些。它在准入时与读取时被校验，不相符是一个
错误。

**两条携带相同字节的消息携带两个附件。** 诱惑在于存一个对象、让两者都指向它，而那会在这条
契约的下一行上失败：

| 如果内容被去重 | 那么 |
|:--|:--|
| 两个附件共用一个对象 | 它们的寿命不再独立 |
| 一条消息被移除 | 只要另一个还指向它，对象就不能被释放 |
| 于是系统需要一个引用计数 | 而每一次移除都必须精确地减一 |

**引用计数正是这条契约要避免的复杂度。** 下面一节说压缩不递减计数，因为一条消息是若干引用
之一，而按消息计数会让附件在仍有消息指向它时消失。去重会让那个计数变成必须。

**存储是廉价的；寿命的 bug 不是。** 一张图片的两个副本花费字节。一个共享对象加一次数错的
引用，花费的是一条指向虚无的消息，而模型无法把它与一个从来就不存在的附件区分开。

**摘要仍然赢得它的位置。** 它检出被截断的上传、被错声明的媒体类型、被损坏的读取——全部发生在
内容抵达模型之前。

#### 寿命

**一个附件的寿命与引用它的会话一样长，不更短。**

| 事件 | 内容会怎样 |
|:--|:--|
| 引用它的消息被压缩掉 | 附件留下；另一条消息可能引用它 |
| 会话结束 | 保留策略决定，而那是一个部署设置 |
| 每一个引用都消失 | 内容成为一个可回收的候选 |

**没有任何东西被引用计数，因为没有任何东西被共享。** 压缩移除的是一条*消息*；那条消息所命名
的附件，按各自的标识符保持可寻址，直到保留策略回收它们。计数只会为去重而存在，而上面一节
拒绝了去重。

**回收永不移除一个活引用所命名的内容。** 这就是保证的全部：悬空引用正是这个组件存在要防止的
失败模式。

#### 一个附件不是什么

| 不是附件 | 属于 |
|:--|:--|
| 一条被溢出的工具结果 | `eutopia-spill`——值在上下文的历史里，按句柄可达 |
| 工作区里的一个文件 | `eutopia-workspace`——它在磁盘上，按路径命名 |
| 一个凭证 | `eutopia-credentials`——一个谁也不得记录的值 |

**区别在于寿命与可达性。** 工作区的文件在模型脚下变化；附件是一条消息携带的不可变内容。
把两者混为一谈，意味着有人编辑一个文件时，一条消息的含义就变了。

#### 本组件保证什么

| 保证 | 它防止的矛盾 |
|:--|:--|
| 消息携带引用 | 一段每轮都因每个附件而增长的转写 |
| 内容在被引用前被准入 | 一个对任何声明为图片的东西都放行的验证器 |
| 身份是一个摘要 | 同一张图片以不同名字存很多次 |
| 压缩不删除内容 | 一条活消息指向一个已消失的附件 |
| 回收尊重引用 | 一个模型无法解析的悬空引用 |
