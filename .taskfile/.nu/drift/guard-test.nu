use std/assert
use ../base/mod.nu [with-temp-dir]
use ./guard.nu [guard-findings known-units scan-unit-definitions]
use ./report.nu [render-markdown]

with-temp-dir {|dir|
    let home = ($dir | path join "home")
    mkdir $home
    'systemd.user.services.new-unit = { };
systemd.services.old-unit.serviceConfig = { };' | save ($home | path join "x.nix")

    let defs = (scan-unit-definitions [$home])
    assert equal ($defs | length) 2
    assert equal (($defs | where kind == "override") | length) 1
    assert equal (($defs | where kind == "unit").0?.name) "new-unit"

    let inventory = {
        known: {
            kind: "service"
            units: ["old-unit"]
        }
    }
    assert equal (known-units $inventory) ["old-unit"]

    let findings = (guard-findings [$home] $inventory)
    assert equal ($findings | length) 1
    assert equal $findings.0?.status "unknown"
    assert equal $findings.0?.coverage "unregistered"

    # guard evidence 必须是 hit list；report 会按 option/unit/file 渲染。
    let report = {
        reportHash: "test"
        generatedAt: "2026-01-01T00:00:00Z"
        repoRev: "test"
        mode: "guard"
        subjects: []
        findings: $findings
    }
    let md = (render-markdown $report)
    assert ($md | str contains "guard:new-unit")
    assert ($md | str contains "new-unit")

    let registered = {
        known: {
            kind: "service"
            units: ["new-unit"]
        }
    }
    assert equal ((guard-findings [$home] $registered) | length) 0
}
print 'guard-test: ok'
