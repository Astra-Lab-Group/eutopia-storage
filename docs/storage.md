# Storage

English | [中文](#中文)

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

**The hub performs no I/O, and that is the design.** A hub that could read would become a
second place a medium is chosen; a deployment that wanted a different medium would have to
change the hub rather than register a backend.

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
update and no transaction. A backend that offered one would let consumers depend on it, and
the next backend would have to offer the same one.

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
record's key, not the value: a listener that received the value would be receiving a copy, and
two listeners would then hold two copies that can diverge.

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

## 中文

### 具名后端、建立在它们之上的域，以及为什么这个枢纽从不触碰介质

#### 范围

本文固定 `eutopia-storage`：一个后端是什么、一个域在其上增加了什么、以及消费者遵循的规则。
它不规定任何一个具体介质把字节存放在哪里——那是后端自己的契约；它也不描述溢出或附件，那是
另外的组件。

#### 两层，一个接缝

| 层 | 拥有 | 不拥有 |
|:--|:--|:--|
| 枢纽 | 一个具名后端的登记表，以及消费者使用的查找 | 读写一个字节 |
| 后端 | 一个介质：文件、数据库、内存 | 数据意味着什么 |
| 域 | 意义：记录、schema、变更通知 | 哪个介质持有它们 |

**枢纽不做任何 I/O，这就是设计。** 一个能读的枢纽会成为第二个「选择介质」的地方；想要换
介质的部署将不得不修改枢纽，而不是登记一个后端。

**消费者依赖的是一个域。** 消费者点名一个域；它从不点名一个后端。这正是让部署可以从文件
迁移到数据库、而消费者毫无察觉的东西。

#### 一个后端

```scheme
(storage-register
  (name json)
  (backend (make-json-backend (root "/var/lib/eutopia/state"))))
```

| 字段 | 含义 |
|:--|:--|
| `name` | 一个域所配置的标识符 |
| `backend` | 后端接口的一个实现 |

**一个后端读写完整的单元。** 这个接口没有查询语言、没有部分更新、没有事务。提供一个的
后端会让消费者依赖它，而下一个后端将不得不提供同一个。

**登记按名字进行，同名登记会替换前一个。** 这就是部署覆盖一个默认值的方式：以同一个名字
登记。

#### 一个域

一个域给一个后端以意义。

| 域的概念 | 后端的概念 |
|:--|:--|
| 一个具名的记录单元 | 一个带有名字的不透明块 |
| 一个记录 schema | 什么都没有——块没有字段 |
| 一个变更通知 | 什么都没有——写就是写 |

**一个域在读写两侧都校验。** 不匹配其 schema 的记录是一个点名了出错字段的错误，而不是一个
被返回、然后稍后绊倒人的值。

**一个域在记录改变时发出一个变更。** 通知点名单元与记录的键，不点名值：收到值的监听者收到
的是一份副本，两个监听者于是持有两份可能分歧的副本。

#### 一致性

**一次写入对之后经由同一个域的读取可见，否则它失败了。** 一个实例之内没有最终一致性。

**不存在跨单元的事务。** 一个必须改动两个单元并让两者都落地的调用者，把一个单元建模错了；
模型提供了「一个单元包含那些必须一起改变的记录」这条路。

**一次失败的写入留下原先的值。** 后端被要求原子地发布：读者看到的要么是旧值，要么是新值，
绝不是一半。做不到这一点的介质不是可用的后端，而这个要求是被陈述的，不是被假定的。

#### 一个介质必须提供什么

| 要求 | 为什么 |
|:--|:--|
| 原子发布 | 读者永远不会观察到一条半成品记录 |
| 跨越重启的持久性 | 重启就消失的状态是缓存，不是存储 |
| 具名枚举 | 一个域可能需要列出存在的东西 |
| 删除 | 移除一条记录是一个操作，不是重写一切 |

**这些没有一条提到性能。** 一个慢的介质是部署问题，有部署层面的答案；一个会丢失写入的
介质是正确性问题，没有答案。

#### 本组件保证什么

| 保证 | 后果 |
|:--|:--|
| 枢纽不触碰任何介质 | 换介质不改变枢纽 |
| 消费者点名域，从不点名后端 | 部署更换介质时消费者毫无察觉 |
| 校验发生在边界 | 一条畸形的记录永远不会抵达消费者 |
| 写入是原子的 | 没有读者看见半个变更 |
| 变更点名键而非值 | 监听者重新读取，而不是累积副本 |
