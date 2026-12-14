use std/assert
use ../base/mod.nu [with-temp-dir]
use ./config.nu [config-text]
use ./report.nu [render-markdown]

let report = {
    schemaVersion: 1
    mode: "ci"
    repoRev: "test"
    generatedAt: "2026-01-01T00:00:00Z"
    reportHash: "abc123"
    subjects: ["pnpm"]
    findings: [
        {
            id: "a:pnpm-config"
            category: "A"
            subject: "pnpm"
            track: "hm"
            source: "home/base/langs/pnpm-config.nix"
            status: "candidate"
            coverage: "partial"
            detail: "上游 option 存在；本地能力未被完全覆盖"
            evidence: {
                option: [
                    {
                        file: "/nix/store/x/modules/programs/pnpm.nix"
                        line: "26"
                        text: "programs.pnpm = {"
                    }
                ]
                unit: []
            }
        }
        {
            id: "b:schema:pnpm-config"
            category: "B"
            subject: "pnpm"
            track: "hm"
            source: "home/base/langs/pnpm-config.nix"
            status: "pass"
            coverage: "schema"
            evidence: {
                url: "https://example.invalid/schema.json"
                strict: true
            }
        }
        {
            id: "c:dagu-package"
            category: "C"
            subject: "dagu"
            track: "nixpkgs"
            source: "pkgs/dagu/default.nix"
            status: "pass"
            coverage: "absent"
            detail: "nixpkgs 尚无 dagu；保留本地"
            evidence: {
                marker: "dagu"
            }
        }
        {
            id: "d2:pnpm-config"
            category: "D"
            subject: "pnpm"
            track: "hm"
            source: "home/base/langs/pnpm-config.nix"
            status: "pass"
            coverage: "effective-config"
            evidence: {
                cmd: ["pnpm" "config" "get" "minimum-release-age"]
                expect: "10080"
                observed: "10080"
            }
        }
    ]
}

let md = (render-markdown $report)
assert ($md | str contains "# config drift audit — agent task")
assert ($md | str contains "## task")
assert ($md | str contains "### A — 上游抽象覆盖不足")
assert ($md | str contains "#### A/partial — 上游只覆盖部分能力")
assert ($md | str contains "source: home/base/langs/pnpm-config.nix")
assert ($md | str contains "C/absent")
assert ($md | str contains "schema: https://example.invalid/schema.json strict=true")
assert ($md | str contains "## 输出要求")
assert ($md | str contains "decisions")

with-temp-dir {|dir|
    let nl = (char newline)
    let nix_file = ($dir | path join "config.nix")
    $"''($nl)key: 1($nl)''($nl)" | save $nix_file
    let nix_text = (config-text $dir { source: "config.nix" })
    assert $nix_text.ok
    assert equal ($nix_text.text | str trim) "key: 1"

    let yaml_file = ($dir | path join "config.yaml")
    $"key: 2($nl)" | save $yaml_file
    let yaml_text = (config-text $dir { source: "config.yaml" })
    assert $yaml_text.ok
    assert equal ($yaml_text.text | str trim) "key: 2"

    let escaped = (config-text $dir { source: "../escape.nix" })
    assert (not $escaped.ok)
}
print 'report-test: ok'
