use std/assert
use ./ownership.nu [config-path-findings ownership-findings]

let inventory = {
    a: {
        kind: "config-file"
        track: "hm"
        subject: "a"
        source: "a.nix"
        paths: {
            linux: "same"
            darwin: "only-a"
        }
        expectedPaths: {
            linux: "same"
        }
    }
    b: {
        kind: "config-file"
        track: "hm"
        subject: "b"
        source: "b.nix"
        paths: {
            linux: "same"
            darwin: "only-b"
        }
        expectedPaths: {
            linux: "wrong"
        }
    }
    c: {
        kind: "config-file"
        track: "hm"
        subject: "c"
        source: "c.nix"
        paths: {
            linux: "unique"
        }
    }
    s1: {
        kind: "service"
        track: "hm"
        subject: "s1"
        units: ["foo"]
    }
    s2: {
        kind: "service"
        track: "hm"
        subject: "s2"
        units: ["foo"]
    }
    s3: {
        kind: "service"
        track: "nixos"
        subject: "s3"
        units: ["foo"]
    }
}

let findings = (ownership-findings $inventory)
assert equal ($findings | length) 2
assert equal (($findings | where coverage == "duplicate-path") | length) 1
assert equal (($findings | where coverage == "duplicate-unit") | length) 1

let path_findings = (config-path-findings $inventory)
assert equal ($path_findings | length) 1
assert equal $path_findings.0?.id "b1:b"

print 'ownership-test: ok'
