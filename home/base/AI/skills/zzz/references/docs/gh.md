---
role: atom
desc: data/gh 2D mismatch 审计（只读）—— shelf plan + inner plan，覆盖 mismatch 与 canonical home
---

## task




### what

***以下是整个prompt的设计哲学（design philosophy），需要先结合 `data/gh` 深入理解整个哲学，再去实际执行。***

---

***术语：***


整个 `data/gh` 里的结构分为三层：

```markdown

shelf -> folder
type -> YAML
topic -> YAML 内容

```


---


***核心模型：***

> shelf 类型：所有 shelf 分为 layers, domains, field, bag 四种。`shelf` 只是 folder 投影，不是模型本身。核心是 **layers (layered DAG) + domain**。以下说明：

```markdown

## layers (横轴分层, layered DAG)

            app
          /  ↑  \
        mw      infra
          \  ↑  /
            os
            hw

注意对该 ascii 的理解：

- 分布式应用: hw -> os -> infra -> mw -> app
- 单机应用 ：hw -> os -> mw -> app
- 纯静态应用：hw -> os -> app

基于此所以这是个 `layered DAG`，而非刻板意义的分层。



---

## domains (竖切)

> 暂时只有 virt / network，不把 storage/security/obs 作为 domain


**domain 标准**（只留 virt/network）：

1. 跨层；
2. 每层有不同知识对象，不是同一质量套在不同对象上；
3. 有独立知识体和分类法；
4. 作为轴能形成稳定 cell，而不是把各层 topic 吸走。

**为什么不是 domain**：

- `storage`：跨层，但知识对象主要是 data/middleware，已被 mw/os/infra 覆盖；作为 domain 会变成第二个 mw。它是 resource/tag。
- `security`：quality/concern；每层有自己的 security，没有单层知识体；作为 domain 会把每层 topic 吸走。它是 tag。
- `observability`：同理，是跨层 capability/quality，不是 domain；tag。


---

## field

AI / algo / langs，独立知识体，不属于 virt/network 纵轴。

---

## bag

`bag = grab bag`，非 stack 的抓包式 shelf，不是 layer/domain；bag 内仍按 type/topic 组织，不是无边界垃圾桶。

其中包括 works / zzz

- works = 工作 bag
- zzz = 个人/off-stack bag；


```



### is

只读审计 `data/gh`，输出 **shelf plan + inner plan**；不改文件。



## rules

### must

1. 只读：不编辑、不移动、不删除任何文件；输出只在对话里。
2. 两阶段：先 `shelf plan`（外层），再 `inner plan`（内层）。shelf plan 有未决项时，inner plan 必须标依赖或停在 unknown。
3. 每个 action row 给：current shelf/type/topic、target、action（move/merge/new/rename/delete）、reason。不要要求 file:line，执行者自己定位。
4. 核心只查 `mismatch + canonical home`：
   - shelf 类型/名字/集合是否对；
   - type 是否在正确 shelf、是否是连贯主题、是否混层/混域；
   - topic 的 (layer, domain) 是否对；
   - 一个概念是否只有一个规范家。
5. `canonical home` 是概念级，不是名字级：同名不同概念允许；同一概念跨 type 出现 → 放 notes 并建议 see-link，不占 action row；不搞全局 topic 唯一。
6. 允许建议新增 topic/type/shelf：只要 2D 网格确实需要。之前“禁止新增”只适用于占位 topic 合并，不是通用规则。
7. 跨切观察（同名不同概念/see-link、`kind: temp` 与 catalog 可见性、thin/empty type）放 notes，不占 action row。
8. 命令单独用 ```bash codeblock；不硬编码路径。

### must not

1. 不把 hygiene 放进核心 plan：stale path refs、`dddd/temp/xxx`、同文件 duplicate topic、comment boundary、images/wiki 引用，全部放 `hint`/CLI，且可选。
2. 不因为 type 跨层就判错：`infra/virt`、`infra/distr`、`os/shell` 这类是 theme；只有 theme 不自洽或 topic 不属于 theme 时才报。
3. 不把 `kind` 当成 `type`。
4. 不生成 comment boundary。

## workflow

### phase 1: check repo exist

先确认当前目录是 docs repo 且有 `data/gh`；否则 gate fail：

```bash
test -f Taskfile.yml && test -d data/gh
```

不通过就停止，不做审计。

### phase 2: shelf-level check

1. 列出 `data/gh` 顶层 shelf。
2. 按 `layer / field / bag` 分类；检查名字、集合、是否多/少/重叠。
3. 对照 layered DAG + domain，输出 shelf plan。只列 action（move/merge/new/rename/delete）；keep 用一句 summary，不逐行列。
4. 无法判断 → unknown，不猜。

### phase 3: shelf-inner check

1. 在每个 shelf 内，逐个 type（YAML）判断主题；检查是否在正确 shelf、是否混层/混域、名字是否匹配内容。
2. 逐个 topic 判断 (layer, domain)；检查是否放错 type/shelf；检查 canonical home。
3. 输出 inner plan：按 shelf 分表，只列 action（move/merge/new type/new topic/rename/delete）；keep 不进表。允许新增，不强制塞回已有。
4. theme 文件（如 infra/virt、infra/distr、os/shell）按 theme 自洽性判断，不按纯 layer 切。


### phase 4: report

合并 shelf plan + inner plan + notes + unknown；只报告，不执行。

## output

**交付：** 一份只读的 data/gh mismatch 报告，含 shelf plan、inner plan、notes、unknown、可选 hint。

### template

```markdown
## gh mismatch audit

### shelf plan
只列 action；keep 用一句 summary。
| action | current | target | reason |
|---|---|---|---|
| move/merge/new/rename/delete | <shelf> | <shelf> | <why> |

### inner plan
按 shelf 分表，只列 action；keep 不进表。`current` / `target` 写 `shelf/type/topic`。
#### mw
| type | topic | current | target | action | reason |
|---|---|---|---|---|---|
| <type> | <topic> | <shelf/type/topic> | <shelf/type/topic> | move/merge/new/rename/delete | <why> |

#### app
| type | topic | current | target | action | reason |
|---|---|---|---|---|---|
| ... | ... | ... | ... | ... | ... |

### notes
- 跨切观察：同名不同概念/see-link、`kind: temp` 与 catalog 可见性、thin/empty type 等；不绑定单行 action 的放这里。

### unknown
- <shelf/type/topic> <why cannot classify>

### no-change
- read-only; no files modified.
```

### hint

执行完成后，应去提示用户是否需要执行以下操作：

- 让 `docs-images/gh` 和 `docs/wiki` 跟 `docs/data/gh` 保持一致性

```bash
docs-cli wiki check
docs-cli images check --images-dir ../docs-images/gh
```

- data/gh 数据一致性处理


```bash
data-cli check gh --include-hidden
data-cli dedup gh
```
