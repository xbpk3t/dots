use std/assert
use ../base/mod.nu [with-temp-dir]
use ./schema.nu [fetch-schema schema-findings schema-strict validate-file]

with-temp-dir {|dir|
    let schema = ($dir | path join "schema.json")
    '{"type":"object","properties":{"good":{"type":"integer"}},"additionalProperties":false}' | save $schema

    let good = ($dir | path join "good.yaml")
    'good: 1' | save $good

    let bad = ($dir | path join "bad.yaml")
    'bad: 1' | save $bad

    let validator = ($dir | path join "fake-check-jsonschema")
    '#!/usr/bin/env bash
set -euo pipefail
if grep -q "^bad:" "$3"; then
  echo "unknown key bad" >&2
  exit 1
fi
exit 0' | save $validator
    ^chmod +x $validator

    assert (schema-strict $schema)
    assert equal (validate-file $schema $good --validator $validator).exit_code 0
    assert equal (validate-file $schema $bad --validator $validator).exit_code 1

    let fetched = (fetch-schema $"file://($schema)" ($dir | path join "fetched.json") --allow-file)
    assert $fetched.ok
    let denied = (fetch-schema $"file://($schema)" ($dir | path join "denied.json"))
    assert (not $denied.ok)

    let inventory = {
        app: {
            kind: "config-file"
            subject: "app"
            track: "hm"
            source: "good.yaml"
            schema: {
                url: $"file://($schema)"
                format: "yaml"
            }
        }
    }
    let findings = (schema-findings $dir $inventory --validator $validator --allow-file)
    assert equal ($findings | length) 1
    assert equal $findings.0?.status "pass"
    assert equal $findings.0?.evidence.strict true
}
print 'schema-test: ok'
