# 候选包节点大小计算（纯函数，便于测试）。
#
# graph 形如 { "<store path>": { narSize: <int>, references: [<store path>] } }，
# 与 `nix path-info -r --json --json-format 1` 的输出一致；键即完整闭包。

# 从 root 沿 references 展开闭包（含 root 自身）。
# 仅用于 baseline 图：baseline 的 -r 以 profile 为根，查其中已安装包的子闭包时用。
export def closure-paths [graph: record, root: string]: nothing -> list<string> {
    mut seen = {}
    mut stack = [$root]
    while ($stack | is-not-empty) {
        let v = ($stack | last)
        $stack = ($stack | drop)
        if (($seen | get -o $v) == null) {
            $seen = ($seen | insert $v true)
            let info = ($graph | get -o $v | default {})
            let refs = ($info | get -o references | default [])
            if ($refs | is-not-empty) { $stack = ($stack ++ $refs) }
        }
    }
    $seen | columns
}

# paths 里每个路径的 narSize 之和；图里缺的路径按 0 计。
export def sum-size [graph: record, paths: list<string>]: nothing -> int {
    if ($paths | is-empty) { return 0 }
    $paths | each {|p|
        let info = ($graph | get -o $p | default {})
        ($info | get -o narSize | default 0)
    } | math sum
}

# Added：闭包里不在 baseline 集合中的路径大小之和。
# baseline 是 path -> true 的集合（见 set-of）。
export def added-size [graph: record, paths: list<string>, baseline: record]: nothing -> int {
    sum-size $graph ($paths | where {|p| ($baseline | get -o $p) == null })
}

# 把路径列表转成 path -> 成员列表 的映射，供 added-size 查询。
export def set-of [paths: list<string>]: nothing -> record {
    $paths | group-by {|p| $p }
}

# 从候选里挑第一个 symlink 作为 profile；目录不算（空 USER 会拼出目录）。
export def pick-profile [candidates: list<string>]: nothing -> string {
    $candidates
    | where {|p| ($p | path type) == 'symlink' }
    | first
    | default ''
}
