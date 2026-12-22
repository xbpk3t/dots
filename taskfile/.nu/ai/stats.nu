# zzz routing statistics: ~/.claude/zzz-stats.json.
#
# Mirrors docs-alfred cmd/skx/internal/skx/stats.go: JSON array of
# {name, last_ts, target, count}; written 0600 with best-effort callers.

use ../base/mod.nu [fail err-msg]
use ./prompt.nu [prompt-list-name]


export def expand-home [path: string] {
    if ($path | str starts-with '~/') {
        $env.HOME | path join ($path | str substring 2..)
    } else if $path == '~' {
        $env.HOME
    } else {
        $path
    }
}

def rfc3339-now [] {
    let s = (date now | format date "%Y-%m-%dT%H:%M:%S%:z")
    $s | str replace -r '\+00:00$' 'Z'
}

export def load-stats [path: string] {
    let p = (expand-home $path)
    if not ($p | path exists) {
        return []
    }
    let raw = (try {
        open --raw $p
    } catch {|e|
        let msg = (err-msg $e)
        fail $"read stats ($path): ($msg)"
    })
    let parsed = (try {
        $raw | from json
    } catch {|e|
        let msg = (err-msg $e)
        fail $"parse stats ($path): ($msg)"
    })
    if $parsed == null { [] } else { $parsed }
}

export def save-stats [path: string, entries: list] {
    let p = (expand-home $path)
    let data = (($entries | to json --indent 2) + "\n")
    $data | save --force $p
    try { ^chmod 600 $p } catch { }
}

export def record-hit [path: string, name: string, target: string] {
    let entries = (load-stats $path)
    let ts = (rfc3339-now)
    let hits = ($entries | enumerate | where {|it| (($it.item | get -o name | default '') == $name) })
    let idx = if ($hits | is-empty) { -1 } else { $hits.0?.index }
    let updated = if $idx >= 0 {
        let old = ($entries | get $idx)
        let new_target = if $target != '' { $target } else { ($old | get -o target | default '') }
        let new_entry = {
            name: ($old | get -o name | default $name)
            last_ts: $ts
            target: $new_target
            count: (($old | get -o count | default 0) + 1)
        }
        $entries | enumerate | each {|it|
            if $it.index == $idx { $new_entry } else { $it.item }
        }
    } else {
        $entries | append {
            name: $name
            last_ts: $ts
            target: $target
            count: 1
        }
    }
    save-stats $path $updated
}

export def suggest [count: int, pct: float] {
    if $count > 0 and $pct > 10.0 {
        'keep'
    } else if $count > 0 and $count < 3 and $pct < 1.0 {
        'demote'
    } else if $count == 0 {
        'drop'
    } else {
        ''
    }
}

export def rank-stats [entries: list, total: int] {
    if ($entries | is-empty) {
        return []
    }
    let sum = ($entries | each {|e| ($e | get -o count | default 0)} | math sum)
    let tot0 = if $total <= 0 { $sum } else { $total }
    let tot = if $tot0 <= 0 { 1 } else { $tot0 }
    let maxc = ($entries | each {|e| ($e | get -o count | default 0)} | math max)
    let sorted = ($entries | sort-by {|e|
        let c = ($e | get -o count | default 0)
        let n = ($e | get -o name | default '')
        let inv = ($maxc - $c)
        let inv_str = ($inv | into string | fill -a r -w 12 -c '0')
        $"($inv_str)\u{0000}($n)"
    })
    $sorted | enumerate | each {|it|
        let e = $it.item
        let count = ($e | get -o count | default 0)
        let pct = (($count / $tot) * 100.0)
        {
            name: ($e | get -o name | default '')
            last_ts: ($e | get -o last_ts | default '')
            sug: (suggest $count $pct)
            rank: ($it.index + 1)
            count: $count
            pct: $pct
        }
    }
}

export def target-exists [refs_dir: string, target: string] {
    let base = ($refs_dir | path expand --no-symlink)
    let exact = ($base | path join ($target + '.md') | path expand --no-symlink)
    if not ($exact == $base or ($exact | str starts-with $"($base)/")) {
        return false
    }
    if ($exact | path exists) {
        return true
    }
    let parent = ($exact | path dirname)
    if not ($parent | path exists) {
        return false
    }
    let want = ($target | path basename)
    let entries = (try { ls -a $parent } catch { return false })
    $entries | where {|e| $e.type != 'dir'} | any {|e|
        let b = ($e.name | path basename)
        let stem = (prompt-list-name $b)
        let ext = ($b | str lowercase | str replace -r '^.*\.' '')
        ($stem == $want) and ($ext == 'md')
    }
}

export def prune-ghosts [entries: list, refs_dir: string] {
    mut kept = []
    mut removed = []
    for e in $entries {
        let target = ($e | get -o target | default '')
        if $target == '' {
            $removed = ($removed | append ($e | get -o name | default ''))
            continue
        }
        if (target-exists $refs_dir $target) {
            $kept = ($kept | append $e)
        } else {
            $removed = ($removed | append ($e | get -o name | default ''))
        }
    }
    { kept: $kept, removed: $removed }
}

def format-1f [x: float] {
    let r = ($x | math round --precision 1)
    let s = ($r | into string)
    if ($s | str contains '.') { $s } else { $s + '.0' }
}

export def stats-text [rankings: list] {
    if ($rankings | is-empty) {
        return "(no stats yet)\n"
    }
    let h_rank = ('rank' | fill -a l -w 4 -c ' ')
    let h_name = ('prompt' | fill -a l -w 16 -c ' ')
    let h_count = ('count' | fill -a r -w 6 -c ' ')
    let h_pct = ('pct' | fill -a r -w 6 -c ' ')
    let h_last = ('last_ts' | fill -a l -w 20 -c ' ')
    let header = $"($h_rank) ($h_name) ($h_count) ($h_pct)  ($h_last) sug\n"
    mut lines = []
    for r in $rankings {
        let rank = ($r.rank | into string | fill -a l -w 4 -c ' ')
        let name = ($r.name | fill -a l -w 16 -c ' ')
        let count = ($r.count | into string | fill -a r -w 6 -c ' ')
        let pct = (format-1f $r.pct | fill -a r -w 5 -c ' ')
        let last_ts = ($r.last_ts | fill -a l -w 20 -c ' ')
        $lines = ($lines | append $"($rank) ($name) ($count) ($pct)%  ($last_ts) ($r.sug)")
    }
    $header + ($lines | str join "\n") + "\n"
}
