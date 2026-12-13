use std/assert
use ../base/mod.nu [with-temp-dir]
use ./probe.nu [probe-findings]

with-temp-dir {|root|
    'good: 1' | save ($root | path join "config.yaml")

    let inventory = {
        app: {
            kind: "config-file"
            track: "hm"
            subject: "app"
            source: "config.yaml"
            paths: {
                linux: "app/config.yaml"
            }
            probe: {
                cmd: ["sh" "-c" "printf 10080"]
                expect: "10080"
                where: "ci"
            }
        }
        bad: {
            kind: "config-file"
            track: "hm"
            subject: "bad"
            source: "config.yaml"
            paths: {
                linux: "app/config.yaml"
            }
            probe: {
                cmd: ["sh" "-c" "printf 1"]
                expect: "10080"
                where: "ci"
            }
        }
        host-only: {
            kind: "service"
            track: "hm"
            subject: "host-only"
            source: "x.nix"
            units: ["host-only"]
            probe: {
                cmd: ["sh" "-c" "true"]
                expect: "0"
                where: "host"
            }
        }
    }

    let findings = (probe-findings $root $inventory --where ci)
    assert equal ($findings | length) 3
    assert equal (($findings | where id == "d2:app").0?.status) "pass"
    assert equal (($findings | where id == "d2:bad").0?.status) "fail"
    assert equal (($findings | where id == "d2:host-only").0?.status) "skipped"
}
print 'probe-test: ok'
