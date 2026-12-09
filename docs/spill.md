# Spill

English | [中文](spill.zh.md)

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

**The interface is `save` and nothing else, plus a resolve for a retrieval.** Deciding what to
save is a caller's job; this component stores and returns.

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
retention policy removed it; the second means the locator was never valid.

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

**The primitive is small because two callers use it.** `save` and `resolve` are all either
one needs.

## Size and the budget

**Spilling is triggered by a budget, and the budget is the caller's.** The component is told
"this value is 419 KB and the budget for this result is 8 KB" and acts; it does not measure the
context and decide for itself.

**A spilled value is charged to the context as the locator.** What remains is the handle, the
size and the label — tens of tokens rather than tens of thousands.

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
