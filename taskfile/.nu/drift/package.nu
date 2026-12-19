use ../nix/pkgs.nu [package-absorption]

# C 类：本地包是否已被 nixpkgs 收编（判定在 package-absorption）。
export def package-findings [root: path, inventory: record]: nothing -> list<record> {
    let result = (package-absorption $root $inventory)
    let landed = ($result | get -o landed | default [])
    $inventory
    | transpose id entry
    | where {|row| $row.entry.kind == "package" }
    | each {|row|
        let entry = $row.entry
        let is_landed = (($landed | where {|item| $item.marker == $entry.marker } | length) > 0)
        {
            id: $"c:($row.id)"
            category: "C"
            subject: $entry.subject
            track: "nixpkgs"
            source: ($entry | get -o source | default "")
            status: (if $is_landed { "candidate" } else { "pass" })
            coverage: (if $is_landed { "absorbed" } else { "absent" })
            detail: (
                if $is_landed {
                    $"nixpkgs 已有 ($entry.marker)"
                } else {
                    $"nixpkgs 尚无 ($entry.marker)；保留本地"
                }
            )
            evidence: {
                marker: $entry.marker
            }
        }
    }
}
