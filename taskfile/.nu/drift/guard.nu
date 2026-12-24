use ../base/mod.nu *
use ./upstream.nu [scan-source]

# inventory 里登记过的所有 service unit。
export def known-units [inventory: record]: nothing -> list<string> {
    $inventory
    | values
    | where {|entry| $entry.kind == "service" }
    | each {|entry| $entry | get -o units | default [] }
    | flatten
    | uniq
}

def classify-unit-definition [hit: record, name: string]: nothing -> string {
    let escaped = ($name | str escape-regex)
    let is_override = ($hit.text =~ $'\.($escaped)\.[A-Za-z]')
    let is_assignment = ($hit.text =~ $'\.($escaped)\s*=')
    if $is_override and not $is_assignment { "override" } else { "unit" }
}

# 扫本地字面量 unit 定义。只扫 home/hosts/modules；不扫 taskfile。
export def scan-unit-definitions [roots: list<path>]: nothing -> list<record> {
    let patterns = [
        'systemd\.(user\.)?services\.(?<name>[A-Za-z0-9_"-]+)'
        'launchd\.(agents|daemons)\.(?<name>[A-Za-z0-9_"-]+)'
    ]

    $roots
    | each {|root|
        $patterns
        | each {|pattern|
            scan-source $root $pattern
            | each {|hit|
                let parsed = ($hit.text | parse -r $pattern)
                if ($parsed | is-empty) {
                    return null
                }
                let name = $parsed.0?.name
                {
                    file: $hit.file
                    line: $hit.line
                    name: $name
                    kind: (classify-unit-definition $hit $name)
                }
            }
            | compact
        }
        | flatten
    }
    | flatten
    | uniq-by file line name
}

# 未登记的字面量定义 -> advisory finding。
export def guard-findings [
    roots: list<path>
    inventory: record
]: nothing -> list<record> {
    let known = (known-units $inventory)
    scan-unit-definitions $roots
    | where {|def| $def.kind == "unit" and not ($def.name in $known) }
    | each {|def|
        {
            id: $"guard:($def.name)"
            category: "A"
            subject: $def.name
            track: "unknown"
            source: $'($def.file):($def.line)'
            status: "unknown"
            coverage: "unregistered"
            detail: "未登记的 unit 字面量"
            evidence: {
                unit: [
                    {
                        file: $def.file
                        line: $def.line
                        text: $def.name
                    }
                ]
            }
        }
    }
}
