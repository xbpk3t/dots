# Markdown report rendering。main.nu 只负责采集，渲染逻辑放这里。

const CATEGORY_LABEL = {
    A: "上游抽象覆盖不足"
    B: "上游接口与配置漂移"
    C: "本地实现被上游收编"
    D: "配置与运行时一致性"
}

const COVERAGE_LABEL = {
    full: "上游模块完整覆盖"
    partial: "上游只覆盖部分能力"
    none: "未找到上游 option/unit"
    extend: "上游模块已启用，本地是 override"
    schema: "schema 校验"
    "path-mismatch": "声明路径与预期不一致"
    absorbed: "已被 nixpkgs 收编"
    absent: "nixpkgs 尚未收编"
    "effective-config": "app 是否真的读到配置"
    "duplicate-path": "重复管理的路径"
    "duplicate-unit": "重复定义的 unit"
    "detector-error": "detector 自身失败"
}

# 报告会进 GitHub issue 并作为 agent prompt；动态字段折叠换行并转义 Markdown。
export def md-escape [value: string]: nothing -> string {
    $value
    | str replace -a (char newline) " "
    | str replace -a "|" "\\|"
    | str replace -a "`" "\\`"
}

export def next-action [finding: record]: nothing -> string {
    let status = $finding.status
    let coverage = ($finding | get -o coverage | default "")
    if $status == "candidate" {
        if $coverage == "full" {
            "建议迁移到上游 module"
        } else {
            "上游只覆盖部分能力；先验证依赖/顺序，再决定迁移或保留"
        }
    } else if $status == "extend" {
        "无需动作；确认 override 仍必要"
    } else if $status == "accepted" {
        "已接受；理由见 inventory"
    } else if $status == "fail" {
        "需要处理；见 evidence"
    } else if $status == "unknown" {
        "证据不足；人工/agent 复核"
    } else if $status == "loose" {
        "schema 非严格；人工复核"
    } else if $status == "skipped" {
        "需要 host-local 执行"
    } else {
        ""
    }
}

export def evidence-lines [finding: record]: nothing -> list<string> {
    let options = ($finding.evidence | get -o option | default [])
    let units = ($finding.evidence | get -o unit | default [])
    mut lines = []
    if ($options | is-not-empty) {
        for hit in ($options | first 2) {
            let file = (md-escape ($hit.file | split row "/" | last 3 | str join "/"))
            let text = (md-escape ($hit.text | str trim))
            $lines ++= [$"  - option: `($text)` — `($file):($hit.line)`"]
        }
    }
    if ($units | is-not-empty) {
        for hit in ($units | first 2) {
            let file = (md-escape ($hit.file | split row "/" | last 3 | str join "/"))
            let text = (md-escape ($hit.text | str trim))
            $lines ++= [$"  - unit: `($text)` — `($file):($hit.line)`"]
        }
    }
    $lines
}

export def evidence-summary [finding: record]: nothing -> string {
    let evidence = ($finding | get -o evidence | default {})
    let url = ($evidence | get -o url | default null)
    if $url != null {
        let strict = ($evidence | get -o strict | default false)
        let url = (md-escape $url)
        $"schema: ($url) strict=($strict)"
    } else {
        let cmd = ($evidence | get -o cmd | default null)
        if $cmd != null {
            let observed = (md-escape ($evidence | get -o observed | default ""))
            let expect = (md-escape ($evidence | get -o expect | default ""))
            let cmd = (md-escape ($cmd | str join " "))
            $"`($cmd)` expect=($expect) observed=($observed)"
        } else {
            ""
        }
    }
}

export def status-count [group: list, status: string]: nothing -> int {
    $group | where status == $status | length
}

export def coverage-label [coverage: string]: nothing -> string {
    $COVERAGE_LABEL | get -o $coverage | default $coverage
}

export def render-markdown [report: record]: nothing -> string {
    let findings = $report.findings
    let subjects = (md-escape ($report | get -o subjects | default [] | str join ", "))
    let attention = ($findings | where status in ["candidate" "fail" "loose" "unknown"])
    mut lines = [
        "# config drift audit — agent task"
        ""
        "你在 dots 仓库里做配置漂移审计。这份报告由 `task nix:drift` 生成；finding 是候选，不是事实。"
        ""
        "## context"
        ""
        $"<!-- reportHash: ($report.reportHash) -->"
        ""
        $"- generatedAt: `($report.generatedAt)`"
        $"- repoRev: `($report.repoRev)`"
        $"- mode: `($report.mode)`"
        $"- reportHash: `($report.reportHash)`"
        $"- inventory subjects: `($subjects)`"
        ""
        "## task"
        ""
        "1. 逐个读 `## report` 里的 finding。"
        "2. 对每个 `candidate` / `fail` / `loose` / `unknown`，打开它引用的本地源码和上游证据，给出判定：`confirmed`、`false-positive`、`needs-info`。"
        "3. `accepted` / `extend` 不要改，除非证据与 inventory 的 reason 矛盾。"
        "4. 只做低风险、可回滚的修改；不要 deploy、不要 commit、不要碰 secrets。"
        "5. 不确定的改动只给 patch plan，不要硬改。"
        ""
        "- `candidate` 待决定；`accepted` 已确认保留；`extend` 上游 module 已启用、本地只是 override；`loose` 非严格 schema 告警；`pass`/`fail`/`unknown`/`skipped` 是检测结果。"
        ""
        "### A — 上游抽象覆盖不足"
        ""
        "- `full`：上游 module 完整覆盖，给迁移 patch。"
        "- `partial`：上游只覆盖部分能力；判断哪些能力可迁移，哪些手写配置必须保留。"
        "- `extend`：上游 module 已启用；确认本地 override 仍然必要。"
        "- `none`：没有上游候选；保持现状。"
        ""
        "### B — 上游接口与配置漂移"
        ""
        "- `schema` pass：无需动作；fail：修配置或 schema；unknown：补证据/依赖后重试。"
        "- `path-mismatch`：修声明路径或 probe。"
        ""
        "### C — 本地实现被 nixpkgs 收编"
        ""
        "- `candidate`：切到 nixpkgs，或保留 marker 并写清 reason。"
        ""
        "### D — 配置所有权与生效性"
        ""
        "- `effective-config` pass：无需动作；fail：修路径/配置。"
        "- `duplicate-path` / `duplicate-unit`：合并/删除重复管理。"
        "- `skipped`：在 host 上跑 `task nix:drift:probe`。"
        ""
        "### CI 处理不了，需要你补"
        ""
        "- [ ] **D3 运行时**：在 host 跑 `task nix:drift:probe`；检查 systemd/launchd 服务与 timer 状态。"
        "- [ ] **B3 功能生命周期**：Atuin AI 等没有 schema 的废弃项；重点看 atuin, pnpm, mihomo, nezha, restic, dagu 的 upstream release notes。"
        "- [ ] **A flake-provided modules**：检查 `inputs.*.homeManagerModules` / `nixosModules` 是否新增模块。"
        "- [ ] **guard 动态 unit**：helper 或动态名字生成的定义不在字面量扫描里。"
        "- [ ] **sm track**：只登记，不审计上游 modules；需要时人工检查 system-manager 生态。"
        ""
        "## report"
        ""
        "### summary"
        ""
        "| category | candidate | accepted | extend | pass | fail | loose | unknown | skipped |"
        "|---|---|---|---|---|---|---|---|---|"
    ]

    for category in ["A" "B" "C" "D"] {
        let group = ($findings | where category == $category)
        $lines ++= [
            $"| ($category) | (status-count $group "candidate") | (status-count $group "accepted") | (status-count $group "extend") | (status-count $group "pass") | (status-count $group "fail") | (status-count $group "loose") | (status-count $group "unknown") | (status-count $group "skipped") |"
        ]
    }
    $lines ++= [
        $"| total | (status-count $findings "candidate") | (status-count $findings "accepted") | (status-count $findings "extend") | (status-count $findings "pass") | (status-count $findings "fail") | (status-count $findings "loose") | (status-count $findings "unknown") | (status-count $findings "skipped") |"
        ""
        "### 需要动作"
        ""
    ]

    if ($attention | is-empty) {
        $lines ++= ["没有 candidate/fail/unknown。" ""]
    } else {
        for finding in $attention {
            let detail = (md-escape ($finding | get -o detail | default ""))
            let source = (md-escape ($finding | get -o source | default ""))
            let subject = (md-escape $finding.subject)
            let source_suffix = if ($source | is-empty) { "" } else { $" — source: ($source)" }
            $lines ++= [$"- `($finding.status)` **($finding.category)** `($finding.id)` — ($subject)：($detail)($source_suffix)"]
            $lines ++= [$"  - 下一步：((next-action $finding))"]
        }
        $lines ++= [""]
    }

    for category in ["A" "B" "C" "D"] {
        let group = ($findings | where category == $category)
        let label = ($CATEGORY_LABEL | get -o $category | default $category)
        $lines ++= [$"### ($category) — ($label)" ""]
        if ($group | is-empty) {
            $lines ++= ["无 finding。" ""]
        } else {
            let coverages = ($group | get coverage | uniq | sort)
            for coverage in $coverages {
                let sub = ($group | where coverage == $coverage)
                let group_label = (coverage-label $coverage)
                $lines ++= [$"#### ($category)/($coverage) — ($group_label)" ""]
                if $coverage == "none" and $category == "A" {
                    let items = ($sub | each {|finding| $finding.id | str replace "a:" "" } | uniq | sort | str join ", ")
                    $lines ++= [$"- 无上游候选：($items)" ""]
                } else if ($sub | all {|finding| $finding.status in ["accepted" "pass"]}) {
                    for finding in $sub {
                        let summary = (evidence-summary $finding)
                        let detail = (md-escape ($finding | get -o detail | default ""))
                        let source = (md-escape ($finding | get -o source | default ""))
                        let subject = (md-escape $finding.subject)
                        let source_suffix = if ($source | is-empty) { "" } else { $" — source: ($source)" }
                        let suffix = (
                            if ($summary | is-not-empty) {
                                $" — ($summary)"
                            } else if ($detail | is-not-empty) {
                                $" — ($detail)"
                            } else {
                                ""
                            }
                        )
                        $lines ++= [$"- `($finding.status)` `($finding.id)` — ($subject)($suffix)($source_suffix)"]
                    }
                    $lines ++= [""]
                } else {
                    for finding in $sub {
                        let detail = (md-escape ($finding | get -o detail | default ""))
                        let source = (md-escape ($finding | get -o source | default ""))
                        let subject = (md-escape $finding.subject)
                        let source_suffix = if ($source | is-empty) { "" } else { $" — source: ($source)" }
                        $lines ++= [$"- `($finding.status)` `($finding.id)` — ($subject)：($detail)($source_suffix)"]
                        $lines ++= (evidence-lines $finding)
                    }
                    $lines ++= [""]
                }
            }
        }
    }

    let skipped = ($findings | where status == "skipped")
    if ($skipped | is-empty) {
        $lines ++= ["当前 inventory 没有 `where = \"host\"` 的 probe 条目。" ""]
    } else {
        $lines ++= ["### D/host-required — 需要 host-local 执行" ""]
        for finding in $skipped {
            let cmd = (md-escape ($finding.evidence | get -o cmd | default [] | str join " "))
            let subject = (md-escape $finding.subject)
            $lines ++= [$"- [ ] `($finding.id)` @ ($subject): `($cmd)`"]
        }
        $lines ++= [""]
    }

    $lines ++= [
        "## 输出要求"
        ""
        "返回一个结构化结果："
        ""
        "1. `decisions` 表：finding id | verdict | action | evidence checked。"
        "2. `patches`：文件 + 修改摘要；没有就写 `none`。"
        "3. `commands`：实际跑过的命令和结果。"
        "4. `open questions`：无法验证的点。"
        ""
        "不要只给叙述；必须包含 `decisions` 表。"
    ]

    $lines | str join (char newline)
}
