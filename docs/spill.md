# Spill

English | [中文](#中文)

Moving a value out of a context, and what the context gets in its place.

## Scope

This document fixes `eutopia-spill`: when a value leaves, what replaces it, and how a caller
gets it back. It does not define retention policy — how long a spilled value lives — and it
does not decide what is worth spilling, which is a compaction concern stated in
[Session](https://github.com/Astra-Lab-Group/eutopia/blob/master/docs/session.md).

## Why a value leaves

**A context has a cost per token, and a tool result can be enormous.** A file read of ten
thousand lines, a command's full output, an image: each is a legitimate result, and each can
exceed what the rest of the task needs.

**The choice is not whether to truncate but whether to lose.** Truncating discards; spilling
keeps the value outside the context and leaves a way to reach it. A model that needs the rest
can ask for it.

## What replaces it

**A spilled value becomes a locator and a hint, not a truncation marker.**

```scheme
(spill-save
  (value the-full-output)
  (label "rg output for pattern in src/"))
;; =>
(spill-ref
  (id "spill-7f3a1b")
  (bytes 419430)
  (label "rg output for pattern in src/")
  (retrieval "Read the first 200 lines with the fs tool at this path"))
```

| Field | Why |
|:--|:--|
| `id` | The handle a caller passes back to retrieve |
| `bytes` | So a model can judge whether the whole thing is worth fetching |
| `label` | What the value was, so the model knows what it is choosing to fetch |
| `retrieval` | How to get it, in the terms the toolset provides |

**A retrieval hint is not a generic instruction.** "The content is stored elsewhere" tells a
model nothing it can act on. A hint names the operation and the arguments that retrieve it,
produced by whoever knows the toolset.

**The locator is stable across a restart.** A handle that a later turn cannot resolve is worse
than no handle: the model believes the value is reachable and finds that it is not.

## What the spill component does not do

| Not this component's | Whose |
|:--|:--|
| Deciding that a value should spill | The caller, or a compaction policy |
| Retaining a spilled value forever | Retention policy — a separate concern with its own answer |
| Replacing a tool result in a transcript | The tool executor or compaction |
| Searching inside a spilled value | The tool that reads it back |

**The interface is `save` and nothing else, plus a resolve for a retrieval.** A component that
also decided what to save would be a policy in a storage primitive, and the two have different
lifetimes: the primitive outlives every policy that uses it.

## Retrieval

**Retrieval is by handle, through the same component.** A caller passes the `id` and receives
the value, or an error naming that the handle is unknown or expired.

| Situation | Result |
|:--|:--|
| The handle is known | The value |
| The handle expired | An error saying so — distinguishable from unknown |
| The handle is unknown | An error saying so |
| The backend cannot be reached | An error naming the backend |

**Expired and unknown are different answers.** The first means the value existed and the
retention policy removed it; the second means the locator was never valid. A caller that got
one message for both would retry the wrong thing.

## Two callers, one primitive

**This component saves and resolves; it does not decide.** Two different components decide,
because two different things can make a context too large, and each is visible from one place
only.

| Trigger | Caller | What it knows |
|:--|:--|:--|
| One result is enormous | The tool executor | The size of the value it just produced |
| The whole context is filling | Compaction | How much of the window remains |

**The first cannot wait for the second.** A 419 KB tool result is already in the context by the
time compaction notices the window is full, and by then the cost has been paid. The executor
acts at the moment it holds the value, before it enters the transcript.

**The second catches what no single result explains.** Twenty small results that are each
individually reasonable can still fill a window; only something watching the total can see it.

**That is why the primitive is small.** A component that decided for itself would have to know
which of the two was asking, and would then be a policy with two masters. `save` and `resolve`
are all either caller needs.

## Size and the budget

**Spilling is triggered by a budget, and the budget is the caller's.** The component is told
"this value is 419 KB and the budget for this result is 8 KB" and acts; it does not measure the
context and decide for itself.

**A spilled value is charged to the context as the locator.** What remains in the context is
the handle, the size and the label — tens of tokens rather than tens of thousands. That saving
is the entire point, so a locator that grew into a summary would defeat it.

**A value below the budget is not spilled.** Spilling a small value adds a retrieval step and
saves nothing.

## What this component guarantees

| Guarantee | Consequence |
|:--|:--|
| The value is kept, not truncated | A model can reach what the context could not hold |
| The locator survives a restart | A handle a later turn cannot resolve is worse than none |
| Expired and unknown are distinguishable | A caller retries the right thing or nothing |
| The handle is cheap | The saving is the reason spilling exists |
| No policy inside the primitive | A change of policy does not change the storage primitive |

## 中文

### 把一个值移出上下文，以及上下文在它原位得到什么

#### 范围

本文固定 `eutopia-spill`：一个值何时离开、什么取代它、以及调用者如何把它取回来。它不定义
保留策略——一个被溢出的值活多久——它也不决定什么值得溢出，那是一个压缩关切，陈述在
[会话](https://github.com/Astra-Lab-Group/eutopia/blob/master/docs/session.zh.md)中。

#### 一个值为什么离开

**上下文按 token 计价，而一条工具结果可能非常巨大。** 读取一万行文件、一条命令的完整输出、
一张图片：每一样都是合理的结果，每一样都可能超出任务其余部分所需。

**选择不是「截断与否」，而是「失去与否」。** 截断是丢弃；溢出把值保存在上下文之外，并留下
一条抵达它的路。需要其余部分的模型可以去索取。

#### 什么取代它

**一个被溢出的值变成一个定位符与一条提示，而不是一个截断标记。**

```scheme
(spill-save
  (value the-full-output)
  (label "rg output for pattern in src/"))
;; =>
(spill-ref
  (id "spill-7f3a1b")
  (bytes 419430)
  (label "rg output for pattern in src/")
  (retrieval "Read the first 200 lines with the fs tool at this path"))
```

| 字段 | 为什么 |
|:--|:--|
| `id` | 调用者传回来取回内容的句柄 |
| `bytes` | 让模型判断整份值是否值得取 |
| `label` | 这个值原本是什么，让模型知道自己在选择取什么 |
| `retrieval` | 如何取到它，用工具集自己的说法 |

**取回提示不是一句泛泛的话。** 「内容存储在别处」没有告诉模型任何可操作的东西。一条提示
点名操作与参数，由知道那套工具集的人产生。

**定位符跨越重启仍然稳定。** 一个之后的轮次无法解析的句柄，比没有句柄更糟：模型以为值可以
够到，然后发现够不到。

#### 溢出组件不做什么

| 不属于本组件 | 属于 |
|:--|:--|
| 判定一个值应当被溢出 | 调用者，或一条压缩策略 |
| 永久保留一个被溢出的值 | 保留策略——另一个有自己答案的关切 |
| 在一段转写中替换工具结果 | 工具执行器或压缩 |
| 在被溢出的值内部搜索 | 把它读回来的那个工具 |

**接口是 `save`，仅此而已，外加一个用于取回的解析。** 一个同时决定存什么的组件，会是一个
藏在存储原语里的策略；而两者的寿命不同：原语比每一个使用它的策略活得更久。

#### 取回

**取回按句柄进行，经由同一个组件。** 调用者传入 `id` 并收到值，或收到一个点名了句柄未知或
已过期的错误。

| 情形 | 结果 |
|:--|:--|
| 句柄已知 | 值 |
| 句柄已过期 | 一个如此说明的错误——与未知可区分 |
| 句柄未知 | 一个如此说明的错误 |
| 后端无法抵达 | 一个点名了后端的错误 |

**过期与未知是两个不同的答案。** 前者意味着值曾经存在、而保留策略移除了它；后者意味着定位符
从未有效。拿到同一条消息的调用者会去重试错误的东西。

#### 两个调用者，一个原语

**本组件保存与解析；它不做决定。** 两个不同的组件做决定，因为两件不同的事会让上下文变得过大，
而每一件只从一个地方可见。

| 触发 | 调用者 | 它知道什么 |
|:--|:--|:--|
| 一条结果非常巨大 | 工具执行器 | 它刚刚产出的值有多大 |
| 整个上下文正在被填满 | 压缩 | 窗口还剩多少 |

**第一种不能等第二种。** 压缩注意到窗口满了的时候，一条 419 KB 的工具结果已经在上下文里，
代价已经付过。执行器在它持有那个值的那一刻行动，在它进入转写之前。

**第二种捕捉没有任何单条结果能解释的东西。** 二十条各自合理的较小结果仍然可以填满一个窗口；
只有盯着总量的东西才看得见。

**这就是原语之所以小的原因。** 一个自行决定的组件将不得不知道是两者中的哪一个在问，于是它
成为一个有两个主人的策略。`save` 与 `resolve` 就是任一调用者所需的全部。

#### 大小与预算

**溢出由预算触发，而预算是调用者的。** 组件被告知「这个值有 419 KB，这条结果的预算是 8 KB」
然后行动；它不测量上下文并自行决定。

**一个被溢出的值以定位符的形式计入上下文。** 留在上下文里的是句柄、大小与标签——几十个 token
而不是几万个。这个节省正是溢出的全部意义，因此一个长成摘要的定位符会毁掉它。

**低于预算的值不被溢出。** 溢出一个小值增加了一次取回，什么也没省下。

#### 本组件保证什么

| 保证 | 后果 |
|:--|:--|
| 值被保存，而非截断 | 模型可以够到上下文装不下的东西 |
| 定位符跨越重启 | 之后无法解析的句柄比没有更糟 |
| 过期与未知可区分 | 调用者重试正确的东西，或者什么都不重试 |
| 句柄是廉价的 | 节省正是溢出存在的理由 |
| 原语内没有策略 | 策略变化不改变存储原语 |
