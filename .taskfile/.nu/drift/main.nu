use ../base/mod.nu *
use ../nix/eval.nu [nix-eval-json]
use ./upstream.nu [a-findings]
use ./guard.nu [guard-findings]
use ./package.nu [package-findings]
use ./schema.nu [schema-findings]
use ./ownership.nu [config-path-findings ownership-findings]
use ./probe.nu [probe-findings]
use ./report.nu [render-markdown]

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

# detector 自身失败时降级成 finding，报告继续生成。
def run-detector [category: string, detector: closure]: nothing -> list<record> {
    try { do $detector } catch {|err| [ (error-finding $category $err.msg) ] }
}

def main [
    --root: path = "."
    --out: path = "drift-out"
    --guard
    --host
    --dry-run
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
    let subjects = (
        $inventory
        | values
        | get -o subject
        | compact
        | uniq
        | sort
    )
    let roots = (local-roots $root)

    let findings = (
        if $guard {
            run-detector "A" {|| guard-findings $roots $inventory }
        } else if $host {
            run-detector "D" {|| probe-findings $root $inventory --where host }
        } else {
            run-detector "A" {|| a-findings $root $inventory }
            | append (run-detector "A" {|| guard-findings $roots $inventory })
            | append (run-detector "C" {|| package-findings $root $inventory })
            | append (run-detector "B" {|| schema-findings $root $inventory --validator $validator })
            | append (run-detector "D" {|| ownership-findings $inventory })
            | append (run-detector "B" {|| config-path-findings $inventory })
            | append (run-detector "D" {|| probe-findings $root $inventory --where ci })
        }
    )

    let findings_json = ($findings | to json --indent 0)
    let report = {
        schemaVersion: 1
        mode: $mode
        repoRev: (repo-rev $root)
        generatedAt: (date now | date to-timezone utc | format date '%Y-%m-%dT%H:%M:%SZ')
        reportHash: ($findings_json | hash sha256)
        subjects: $subjects
        findings: $findings
    }

    if $dry_run {
        print (render-markdown $report)
        print $"dry-run: would write ($out | path join "drift.md")"
    } else {
        try { mkdir $out } catch { }
        (render-markdown $report) | save --force ($out | path join "drift.md")
    }

    let fail_count = ($findings | where status == "fail" | length)
    let unknown_count = ($findings | where status == "unknown" | length)
    print $"drift: ($mode) findings=($findings | length) fail=($fail_count) unknown=($unknown_count) -> ($out | path join "drift.md")"
}
