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

def finding-line [finding: record]: nothing -> string {
    let coverage = ($finding | get -o coverage | default "")
    let detail = ($finding | get -o detail | default "")
    $"- `($finding.status)` **($finding.category)** `($finding.id)` — ($finding.subject) ($coverage) ($detail)"
}

def render-markdown [report: record]: nothing -> string {
    let findings = $report.findings
    mut lines = [
        "# config drift"
        ""
        $"- mode: `($report.mode)`"
        $"- repoRev: `($report.repoRev)`"
        $"- reportHash: `($report.reportHash)`"
        $"- generatedAt: `($report.generatedAt)`"
        ""
        "## summary"
        ""
        $"- pass: ($findings | where status == "pass" | length)"
        $"- candidate: ($findings | where status == "candidate" | length)"
        $"- accepted: ($findings | where status == "accepted" | length)"
        $"- extend: ($findings | where status == "extend" | length)"
        $"- skipped: ($findings | where status == "skipped" | length)"
        $"- fail: ($findings | where status == "fail" | length)"
        $"- unknown: ($findings | where status == "unknown" | length)"
        ""
    ]

    for category in ["A" "B" "C" "D"] {
        let group = ($findings | where category == $category)
        if ($group | is-not-empty) {
            $lines ++= [$"## ($category)" ""]
            for finding in $group {
                $lines ++= [(finding-line $finding)]
                let options = ($finding.evidence | get -o option | default [])
                if ($options | is-not-empty) {
                    for hit in ($options | first 2) {
                        let file = ($hit.file | split row "/" | last 3 | str join "/")
                        let text = ($hit.text | str trim)
                        $lines ++= [$"  - option: `($text)` — `($file):($hit.line)`"]
                    }
                }
                let units = ($finding.evidence | get -o unit | default [])
                if ($units | is-not-empty) {
                    for hit in ($units | first 2) {
                        let file = ($hit.file | split row "/" | last 3 | str join "/")
                        let text = ($hit.text | str trim)
                        $lines ++= [$"  - unit: `($text)` — `($file):($hit.line)`"]
                    }
                }
            }
            $lines ++= [""]
        }
    }

    let host_required = ($findings | where status == "skipped")
    if ($host_required | is-not-empty) {
        $lines ++= [
            "## host-required probes"
            ""
            "CI 无法执行这些 probe；在对应 host 上跑 `task nix:drift:probe`。"
            ""
        ]
        for finding in $host_required {
            let cmd = ($finding.evidence | get -o cmd | default [] | str join " ")
            $lines ++= [$"- [ ] `($finding.id)` @ ($finding.subject): `($cmd)`"]
        }
        $lines ++= [""]
    }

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
        findings: $findings
    }

    try { mkdir $out } catch { }
    ($report | to json --indent 2) | save --force ($out | path join "drift.json")
    (render-markdown $report) | save --force ($out | path join "drift.md")

    let fail_count = ($findings | where status == "fail" | length)
    let unknown_count = ($findings | where status == "unknown" | length)
    print $"drift: ($mode) findings=($findings | length) fail=($fail_count) unknown=($unknown_count) -> ($out)"
}
