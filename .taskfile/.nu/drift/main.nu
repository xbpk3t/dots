use ../base/mod.nu *
use ../nix/eval.nu [nix-eval-json]
use ./upstream.nu [a-findings]
use ./guard.nu [guard-findings]
use ./package.nu [package-findings]
use ./schema.nu [schema-findings]
use ./ownership.nu [config-path-findings ownership-findings]
use ./probe.nu [probe-findings]

def load-inventory [root: path]: nothing -> record {
    nix-eval-json 'import ./lib/drift/inventory.nix' --expression --cwd $root
}

def repo-rev [root: path]: nothing -> string {
    let res = (run-capture ['git' '-C' ($root | into string) 'rev-parse' '--short' 'HEAD'])
    if $res.exit_code == 0 {
        $res.stdout | str trim
    } else {
        "unknown"
    }
}

def local-roots [root: path]: nothing -> list<path> {
    [
        ($root | path join "home")
        ($root | path join "hosts")
        ($root | path join "modules")
    ]
    | where {|path| $path | path exists }
}

def error-finding [category: string, message: string]: nothing -> record {
    {
        id: $"error:($category)"
        category: $category
        subject: "internal"
        track: "unknown"
        source: "drift"
        status: "unknown"
        coverage: "detector-error"
        evidence: {
            error: $message
        }
    }
}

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
    "effective-config": "app 是否真的读到配置"
    "duplicate-path": "重复管理的路径"
    "duplicate-unit": "重复定义的 unit"
    "detector-error": "detector 自身失败"
}

def next-action [finding: record]: nothing -> string {
    let status = $finding.status
    let coverage = ($finding | get -o coverage | default "")
    if $status == "candidate" {
        if $coverage == "full" {
            "建议迁移到上游 module"
        } else {
            "上游只覆盖部分能力；评估迁移 package/env，保留手写配置"
        }
    } else if $status == "extend" {
        "无需动作；确认 override 仍必要"
    } else if $status == "accepted" {
        "已接受；理由见 inventory"
    } else if $status == "fail" {
        "需要处理；见 evidence"
    } else if $status == "unknown" {
        "证据不足；人工/agent 复核"
    } else if $status == "skipped" {
        "需要 host-local 执行"
    } else {
        ""
    }
}

def evidence-lines [finding: record]: nothing -> list<string> {
    let options = ($finding.evidence | get -o option | default [])
    let units = ($finding.evidence | get -o unit | default [])
    mut lines = []
    if ($options | is-not-empty) {
        for hit in ($options | first 2) {
            let file = ($hit.file | split row "/" | last 3 | str join "/")
            let text = ($hit.text | str trim)
            $lines ++= [$"  - option: `($text)` — `($file):($hit.line)`"]
        }
    }
    if ($units | is-not-empty) {
        for hit in ($units | first 2) {
            let file = ($hit.file | split row "/" | last 3 | str join "/")
            let text = ($hit.text | str trim)
            $lines ++= [$"  - unit: `($text)` — `($file):($hit.line)`"]
        }
    }
    $lines
}

def evidence-summary [finding: record]: nothing -> string {
    let evidence = ($finding | get -o evidence | default {})
    let url = ($evidence | get -o url | default null)
    if $url != null {
        let strict = ($evidence | get -o strict | default false)
        $"schema: ($url) strict=($strict)"
    } else {
        let cmd = ($evidence | get -o cmd | default null)
        if $cmd != null {
            let observed = ($evidence | get -o observed | default "")
            let expect = ($evidence | get -o expect | default "")
            $"`($cmd | str join " ")` expect=($expect) observed=($observed)"
        } else {
            ""
        }
    }
}

def status-count [group: list, status: string]: nothing -> int {
    $group | where status == $status | length
}

def coverage-label [coverage: string]: nothing -> string {
    $COVERAGE_LABEL | get -o $coverage | default $coverage
}

def render-markdown [report: record]: nothing -> string {
    let findings = $report.findings
    let subjects = ($report | get -o subjects | default [] | str join ", ")
    let attention = ($findings | where status in ["candidate" "fail" "unknown"])
    mut lines = [
        "# config drift report"
        ""
        $"<!-- reportHash: ($report.reportHash) -->"
        ""
        $"- generatedAt: `($report.generatedAt)`"
        $"- repoRev: `($report.repoRev)`"
        $"- inventory subjects: `($subjects)`"
        $"- mode: `($report.mode)`"
        $"- reportHash: `($report.reportHash)`"
        ""
        "## 怎么读"
        ""
        "- **A**：上游抽象覆盖不足 —— 手写 systemd/launchd/config 是否已被 HM/NixOS/nix-darwin module 覆盖。"
        "- **B**：上游接口与配置漂移 —— schema、路径、app 是否真的读到配置。"
        "- **C**：本地实现被 nixpkgs 收编。"
        "- **D**：配置所有权与生效性 —— 重复 path/unit、app probe。"
        "- `candidate` 待决定；`accepted` 已确认保留；`extend` 上游 module 已启用、本地只是 override；`pass`/`fail`/`unknown`/`skipped` 是检测结果。"
        ""
        "## summary"
        ""
        "| category | candidate | accepted | extend | pass | fail | unknown | skipped |"
        "|---|---|---|---|---|---|---|---|"
    ]

    for category in ["A" "B" "C" "D"] {
        let group = ($findings | where category == $category)
        $lines ++= [
            $"| ($category) | (status-count $group "candidate") | (status-count $group "accepted") | (status-count $group "extend") | (status-count $group "pass") | (status-count $group "fail") | (status-count $group "unknown") | (status-count $group "skipped") |"
        ]
    }
    $lines ++= [
        $"| total | (status-count $findings "candidate") | (status-count $findings "accepted") | (status-count $findings "extend") | (status-count $findings "pass") | (status-count $findings "fail") | (status-count $findings "unknown") | (status-count $findings "skipped") |"
        ""
        "## 需要动作"
        ""
    ]

    if ($attention | is-empty) {
        $lines ++= ["没有 candidate/fail/unknown。" ""]
    } else {
        for finding in $attention {
            let detail = ($finding | get -o detail | default "")
            $lines ++= [$"- `($finding.status)` **($finding.category)** `($finding.id)` — ($finding.subject)：($detail)"]
            $lines ++= [$"  - 下一步：((next-action $finding))"]
        }
        $lines ++= [""]
    }

    for category in ["A" "B" "C" "D"] {
        let group = ($findings | where category == $category)
        let label = ($CATEGORY_LABEL | get -o $category | default $category)
        $lines ++= [$"## ($category) — ($label)" ""]
        if ($group | is-empty) {
            $lines ++= ["无 finding。" ""]
        } else {
            let coverages = ($group | get coverage | uniq | sort)
            for coverage in $coverages {
                let sub = ($group | where coverage == $coverage)
                let group_label = (coverage-label $coverage)
                $lines ++= [$"### ($category)/($coverage) — ($group_label)" ""]
                if $coverage == "none" and $category == "A" {
                    let items = ($sub | each {|finding| $"($finding.subject)@($finding.track)" } | uniq | sort | str join ", ")
                    $lines ++= [$"- 无上游候选：($items)" ""]
                } else if ($sub | all {|finding| $finding.status in ["accepted" "pass"]}) {
                    for finding in $sub {
                        let summary = (evidence-summary $finding)
                        let suffix = if ($summary | is-empty) { "" } else { $" — ($summary)" }
                        $lines ++= [$"- `($finding.status)` `($finding.id)` — ($finding.subject)($suffix)"]
                    }
                    $lines ++= [""]
                } else {
                    for finding in $sub {
                        let detail = ($finding | get -o detail | default "")
                        $lines ++= [$"- `($finding.status)` `($finding.id)` — ($finding.subject)：($detail)"]
                        $lines ++= (evidence-lines $finding)
                    }
                    $lines ++= [""]
                }
            }
        }
    }

    $lines ++= [
        "## 交给本地 agent / host"
        ""
        "CI 只跑静态 + Linux 沙箱；以下项目不在 CI 结果里："
        ""
        "- [ ] **D3 运行时**：在 host 跑 `task nix:drift:probe`；检查 systemd/launchd 服务与 timer 状态。"
        "- [ ] **B3 功能生命周期**：Atuin AI 等没有 schema 的废弃项；重点看 atuin, pnpm, mihomo, nezha, restic, dagu 的 upstream release notes。"
        "- [ ] **A flake-provided modules**：检查 `inputs.*.homeManagerModules` / `nixosModules` 是否新增模块。"
        "- [ ] **guard 动态 unit**：helper 或动态名字生成的定义不在字面量扫描里。"
        ""
    ]

    let skipped = ($findings | where status == "skipped")
    if ($skipped | is-empty) {
        $lines ++= ["当前 inventory 没有 `where = \"host\"` 的 probe 条目。" ""]
    } else {
        $lines ++= ["### host-required probes" ""]
        for finding in $skipped {
            let cmd = ($finding.evidence | get -o cmd | default [] | str join " ")
            $lines ++= [$"- [ ] `($finding.id)` @ ($finding.subject): `($cmd)`"]
        }
        $lines ++= [""]
    }

    $lines ++= [
        "给 agent 的指令：对 `candidate`/`fail`/`unknown` 读 evidence 与 inventory reason，输出 migrate/keep 决策和 patch 建议；不要自动应用。"
        ""
    ]

    $lines | str join (char newline)
}

def main [
    --root: path = "."
    --out: path = "drift-out"
    --ci
    --guard
    --host
    --validator: string = "check-jsonschema"
]: nothing -> nothing {
    let root = ($root | path expand)
    let out = ($out | path expand)
    let mode = (
        if $guard {
            "guard"
        } else if $host {
            "host"
        } else {
            "ci"
        }
    )
    let inventory = (load-inventory $root)
    let subjects = ($inventory | values | get subject | uniq | sort)
    let roots = (local-roots $root)

    let findings = (
        if $guard {
            try {
                guard-findings $roots $inventory
            } catch {|err|
                [ (error-finding "A" $err.msg) ]
            }
        } else if $host {
            try {
                probe-findings $root $inventory --where host
            } catch {|err|
                [ (error-finding "D" $err.msg) ]
            }
        } else {
            let a = (
                try { a-findings $root $inventory } catch {|err| [ (error-finding "A" $err.msg) ] }
            )
            let g = (
                try { guard-findings $roots $inventory } catch {|err| [ (error-finding "A" $err.msg) ] }
            )
            let c = (
                try { package-findings $root } catch {|err| [ (error-finding "C" $err.msg) ] }
            )
            let s = (
                try {
                    schema-findings $root $inventory --validator $validator
                } catch {|err| [ (error-finding "B" $err.msg) ] }
            )
            let o = (
                try { ownership-findings $inventory } catch {|err| [ (error-finding "D" $err.msg) ] }
            )
            let b1 = (
                try { config-path-findings $inventory } catch {|err| [ (error-finding "B" $err.msg) ] }
            )
            let p = (
                try {
                    probe-findings $root $inventory --where ci
                } catch {|err| [ (error-finding "D" $err.msg) ] }
            )
            $a
            | append $g
            | append $c
            | append $s
            | append $o
            | append $b1
            | append $p
        }
    )

    let findings_json = ($findings | to json --indent 0)
    let report = {
        schemaVersion: 1
        mode: $mode
        repoRev: (repo-rev $root)
        generatedAt: (date now | format date '%Y-%m-%dT%H:%M:%SZ')
        reportHash: ($findings_json | hash sha256)
        subjects: $subjects
        findings: $findings
    }

    try { mkdir $out } catch { }
    (render-markdown $report) | save --force ($out | path join "drift.md")

    let fail_count = ($findings | where status == "fail" | length)
    let unknown_count = ($findings | where status == "unknown" | length)
    print $"drift: ($mode) findings=($findings | length) fail=($fail_count) unknown=($unknown_count) -> ($out | path join "drift.md")"
}
