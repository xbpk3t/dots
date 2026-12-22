# zzz prompt pipeline dependency graph.
#
# Mirrors docs-alfred cmd/skx/internal/skx/graph.go: nodes are routable prompt
# names, edges come from frontmatter pipeline entries (serial), dangling edges
# are reported separately, and cycles are canonicalized and sorted.

use ./prompt.nu [index-dir]

def drop-last [xs: list] {
    if ($xs | is-empty) {
        []
    } else {
        $xs | slice 0..<(($xs | length) - 1)
    }
}

def canonical-cycle-key [c: list] {
    if ($c | length) < 2 {
        return ($c | str join "\u{0000}")
    }
    let body = ($c | slice 0..<(($c | length) - 1))
    let first = ($body.0?)
    let start_rec = ($body | enumerate | reduce -f {idx: 0, val: $first} {|it, acc|
        if $it.item < $acc.val {
            {idx: $it.index, val: $it.item}
        } else {
            $acc
        }
    })
    let start = ($start_rec | get idx)
    let tail = ($body | slice $start..)
    let head = if $start == 0 { [] } else { $body | slice 0..<$start }
    let rotated = ($tail | append $head)
    let with_close = ($rotated | append ($rotated.0?))
    $with_close | str join "\u{0000}"
}

def dedup-cycles [cycles: list] {
    mut seen = {}
    mut out = []
    for c in $cycles {
        let key = (canonical-cycle-key $c)
        if ($seen | get -o $key) == null {
            $seen = ($seen | upsert $key true)
            $out = ($out ++ [$c])
        }
    }
    $out
}

def sort-cycles [cycles: list] {
    $cycles | sort-by {|c|
        let len_key = ($c | length | into string | fill -a r -w 12 -c '0')
        let body_key = ($c | str join "\u{0000}")
        $"($len_key)\u{0000}($body_key)"
    }
}

export def find-cycles [node_set: record, edges: list] {
    mut adj = {}
    for e in $edges {
        if (($node_set | get -o $e.from) != null) and (($node_set | get -o $e.to) != null) {
            let prev = ($adj | get -o $e.from | default [])
            $adj = ($adj | upsert $e.from ($prev | append $e.to))
        }
    }
    let starts = ($adj | columns | sort)
    mut state = {}
    mut path = []
    mut frames = []
    mut cycles = []

    for start in $starts {
        if (($state | get -o $start | default 0) != 0) {
            continue
        }
        $state = ($state | upsert $start 1)
        $path = ($path | append $start)
        $frames = ($frames | append {u: $start, idx: 0})

        while ($frames | is-not-empty) {
            let top = ($frames | last)
            let u = $top.u
            let neighbors = ($adj | get -o $u | default [])
            if $top.idx >= ($neighbors | length) {
                $frames = (drop-last $frames)
                $path = (drop-last $path)
                $state = ($state | upsert $u 2)
                continue
            }
            let v = ($neighbors | get $top.idx)
            let cur = $frames
            let last_idx = (($cur | length) - 1)
            $frames = ($cur | enumerate | each {|it|
                if $it.index == $last_idx {
                    {u: $it.item.u, idx: ($it.item.idx + 1)}
                } else {
                    $it.item
                }
            })
            let st = ($state | get -o $v | default 0)
            if $st == 1 {
                let pos_rec = ($path | enumerate | where {|it| $it.item == $v} | first)
                let pos = ($pos_rec | get index)
                let rest = ($path | slice $pos..)
                let cyc = ($rest | append $v)
                $cycles = ($cycles ++ [$cyc])
            } else if $st == 0 {
                $state = ($state | upsert $v 1)
                $path = ($path | append $v)
                $frames = ($frames | append {u: $v, idx: 0})
            }
        }
    }

    sort-cycles (dedup-cycles $cycles)
}

export def build-graph-from-index [idx: record] {
    let routable = $idx.routable
    let names = ($routable | columns | sort)
    mut edges = []
    for name in $names {
        let p = ($routable | get $name)
        for to in ($p | get -o pipeline | default []) {
            $edges = ($edges | append {from: $name, to: $to, mode: 'serial'})
        }
    }
    let node_set = ($names | reduce -f {} {|n, acc| $acc | upsert $n true})

    mut filtered = []
    mut dangling = []
    for e in $edges {
        if ($node_set | get -o $e.to) == null {
            let s = ([$e.from '→' $e.to '(' $e.mode ')'] | str join '')
            $dangling = ($dangling | append $s)
            continue
        }
        $filtered = ($filtered | append $e)
    }

    mut seen_edges = {}
    mut deduped = []
    for e in $filtered {
        let k = ([$e.from $e.to $e.mode] | str join "\u{0000}")
        if ($seen_edges | get -o $k) == null {
            $seen_edges = ($seen_edges | upsert $k true)
            $deduped = ($deduped | append $e)
        }
    }
    let sorted_edges = ($deduped | sort-by {|e|
        ([$e.from $e.to $e.mode] | str join "\u{0000}")
    })

    let cycles = (find-cycles $node_set $sorted_edges)
    let graph = {
        nodes: $names
        edges: $sorted_edges
        cycles: $cycles
    }
    { graph: $graph, dangling: $dangling }
}

export def build-graph [dir: string] {
    let idx = (index-dir $dir)
    let built = (build-graph-from-index $idx)
    { graph: $built.graph, skipped: ($idx.skipped | append $built.dangling) }
}
