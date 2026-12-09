# Storage

English | [中文](storage.zh.md)

Named backends, the domains built on them, and why the hub itself never touches a medium.

## Scope

This document fixes `eutopia-storage`: what a backend is, what a domain adds, and the rules a
consumer follows. It does not state where any particular medium stores bytes — that is a
backend's own contract — and it does not describe spill or attachments, which are separate
components.

## Two layers, one seam

| Layer | Owns | Does not own |
|:--|:--|:--|
| Hub | A registry of named backends, and the lookup consumers use | Reading or writing a byte |
| Backend | A medium: files, a database, memory | What the data means |
| Domain | Meaning: records, schemas, change notification | Which medium holds them |

**The hub performs no I/O.** A backend owns the medium; a deployment changes medium by
registering a backend.

**A domain is what a consumer depends on.** A consumer names a domain; it never names a
backend. That is what lets a deployment move from files to a database without a consumer
learning about it.

## A backend

```scheme
(storage-register
  (name json)
  (backend (make-json-backend (root "/var/lib/eutopia/state"))))
```

| Field | Meaning |
|:--|:--|
| `name` | The identifier a domain configures |
| `backend` | An implementation of the backend interface |

**A backend reads and writes whole units.** The interface has no query language, no partial
update and no transaction.

**Registration is by name, and a second registration of the same name replaces the first.**
That is how a deployment overrides a default: it registers under the same name.

## A domain

A domain gives a backend meaning.

| Domain concept | Backend concept |
|:--|:--|
| A named unit of records | An opaque blob with a name |
| A record schema | Nothing — a blob has no fields |
| A change notification | Nothing — a write is a write |

**A domain validates on read and on write.** A record that does not match its schema is an
error with the offending field named, not a value returned and tripped over later.

**A domain emits a change when a record changes.** The notification names the unit and the
record's key, not the value.

## Consistency

**A write is visible to a later read through the same domain, or it failed.** There is no
eventual consistency inside one instance.

**There is no transaction across units.** A caller that must change two units and have both
land has one unit wrongly modelled; the model provides for a unit to contain the records that
must change together.

**A failed write leaves the previous value.** The backend is required to publish atomically:
a reader sees the old value or the new one, never a partial one. A medium that cannot do this
is not a usable backend, and the requirement is stated rather than assumed.

## What a medium must provide

| Requirement | Why |
|:--|:--|
| Atomic publication | A reader never observes a partial record |
| Durable across restart | State that vanished on restart is a cache, not storage |
| Named enumeration | A domain may need to list what exists |
| Deletion | Removing a record is an operation, not a rewrite of everything |

**None of these mention performance.** A medium that is slow is a deployment problem with a
deployment answer; a medium that loses a write is a correctness problem with no answer.

## What this component guarantees

| Guarantee | Consequence |
|:--|:--|
| The hub touches no medium | Changing the medium does not change the hub |
| A consumer names a domain, never a backend | A deployment moves media without a consumer learning about it |
| Validation happens at the boundary | A malformed record never reaches a consumer |
| A write is atomic | No reader sees half a change |
| A change names a key, not a value | Listeners re-read; they do not accumulate copies |
