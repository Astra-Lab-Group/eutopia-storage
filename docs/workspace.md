# Workspace

English | [中文](workspace.zh.md)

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
measured against.** A path with `..` in it, or one traversing a symlink out of the root, is
ambiguous until resolved.

**A workspace is registered once and referred to by name.** Tools take a workspace name, not a
raw path.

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

**Membership has one definition.** It is stated in
[Confinement](https://github.com/Astra-Lab-Group/eutopia-execution/blob/master/docs/confinement.md)
and nowhere else.

**Canonicalisation is this component's contribution to that answer.** A path with `..` in it, or
one traversing a link out of the root, is resolved once at registration; the policy compares
canonical forms.

## Membership

**A session is bound to a workspace, and the binding is recorded in the session.**

| Question | Answer |
|:--|:--|
| Can a session be bound to two workspaces | Not at one time; a task operates in one place |
| Can a workspace have many sessions | Yes, and that is ordinary |
| Is the binding durable | Yes — a resumed session returns to its workspace |

**The binding is in the session record, not in this component's memory.** A resumed session
returns to the directory it was working in.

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

**This component names the boundary; it does not enforce it.** A file tool writing a path, a
terminal running a command, and a program-to-tool executor all take "inside the workspace" from
one place and enforce it in their own dialect.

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
