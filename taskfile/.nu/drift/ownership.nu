use ../base/mod.nu *

# 同一 key 被多条 inventory 记录管理 -> fail finding。
def duplicate-findings [
    rows: list
    key: closure
    id_prefix: string
    coverage: string
    detail: string
]: nothing -> list<record> {
    $rows
    | group-by $key
    | transpose group items
    | where {|entry| (($entry.items | get id | uniq | length) > 1) }
    | each {|entry|
        {
            id: $"($id_prefix):($entry.group)"
            category: "D"
            subject: $entry.group
            track: "mixed"
            source: ($entry.items | get id | str join ", ")
            status: "fail"
            coverage: $coverage
            detail: $detail
            evidence: {
                implementations: ($entry.items | get id)
            }
        }
    }
}

# D1：同一平台上的同一 target path / 同一 track 上的同一 unit 被多处管理。
export def ownership-findings [inventory: record]: nothing -> list<record> {
    let rows = ($inventory | transpose id entry)

    let path_rows = (
        $rows
        | where {|row| $row.entry.kind == "config-file" }
        | each {|row|
            let paths = ($row.entry | get -o paths | default {})
            $paths
            | transpose platform path
            | each {|path| {
                id: $row.id
                platform: $path.platform
                key: $path.path
            }}
        }
        | flatten
    )
    let unit_rows = (
        $rows
        | where {|row| $row.entry.kind == "service" }
        | each {|row|
            let units = ($row.entry | get -o units | default [])
            $units
            | each {|unit| {
                id: $row.id
                track: $row.entry.track
                key: $unit
            }}
        }
        | flatten
    )

    duplicate-findings $path_rows {|item| $"($item.platform):($item.key)" } "d1:path" "duplicate-path" "同一 path 被多处管理"
    | append (
        duplicate-findings $unit_rows {|item| $"($item.track):($item.key)" } "d1:unit" "duplicate-unit" "同一 unit 被多处定义"
    )
}

# B1：声明 path 与预期 path 不一致。没有 expectedPaths 的条目由 probe 兜底。
export def config-path-findings [inventory: record]: nothing -> list<record> {
    $inventory
    | transpose id entry
    | where {|row|
        $row.entry.kind == "config-file" and ($row.entry | get -o expectedPaths) != null
    }
    | each {|row|
        let expected = $row.entry.expectedPaths
        let actual = ($row.entry | get -o paths | default {})
        let mismatch = (
            $expected
            | transpose platform path
            | where {|item| ($actual | get -o $item.platform) != $item.path }
        )
        if ($mismatch | is-empty) {
            return null
        }
        {
            id: $"b1:($row.id)"
            category: "B"
            subject: $row.entry.subject
            track: $row.entry.track
            source: $row.entry.source
            status: "fail"
            coverage: "path-mismatch"
            detail: "声明路径与 expectedPaths 不一致"
            evidence: {
                expected: $expected
                actual: $actual
            }
        }
    }
    | compact
}
