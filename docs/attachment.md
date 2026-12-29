# Attachment

English | [中文](attachment.zh.md)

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

**A transcript carries references, not bytes.** Each turn carries the references of the
messages in the context.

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
policy collects them.

**Collection never removes content a live reference names.** That is the whole of the
guarantee: a dangling reference is the failure mode this component exists to prevent.

## Chunked staging

**A large upload arrives in numbered chunks and is admitted at a commit.** Open an upload with
its media type and total size; the bytes follow as numbered chunks, in any order, possibly
repeated, possibly concurrent; a status answers which indices are already stored; a commit
assembles them and admits the content — the declaration made at open is what it is held to.

| Step | What it does | Failure |
|:--|:--|:--|
| open | Declares media type and total size; answers an upload-id and a chunk size | No media type declared: no upload is opened |
| chunk | Stores one numbered chunk (an index sent twice overwrites) | Unknown upload-id: nothing is stored |
| status | The indices received so far, for resuming | — |
| commit | Assembles in index order, checks the declared size and any declared digest, then admission | Size or digest mismatch: refused, staged chunks dropped |
| abort | Drops the staged chunks of an abandoned upload | Unknown upload-id: harmless |

**A commit's refusal drops the upload.** A retry after a bad upload starts again from open:
the staged chunks are not kept for a second attempt at a different declaration.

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
