use std/assert
use ../base/mod.nu [with-temp-dir]
use ./guard.nu [guard-findings known-units scan-unit-definitions]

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

    let registered = {
        known: {
            kind: "service"
            units: ["new-unit"]
        }
    }
    assert equal ((guard-findings [$home] $registered) | length) 0
}
print 'guard-test: ok'
