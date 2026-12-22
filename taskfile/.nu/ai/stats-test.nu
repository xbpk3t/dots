use std/assert
use ../base/mod.nu [with-temp-dir]
use ./stats.nu [
    load-stats
    prune-ghosts
    rank-stats
    record-hit
    save-stats
    stats-text
    suggest
    target-exists
]

# rank order and suggestion rules
let rankings = (rank-stats [{name: a, count: 2}, {name: b, count: 100}, {name: c, count: 1}] 400)
assert equal ($rankings | length) 3
assert equal $rankings.0?.name 'b'
assert equal $rankings.0?.rank 1
assert equal $rankings.1?.name 'a'
assert equal $rankings.2?.name 'c'
assert equal $rankings.0?.sug 'keep'
assert equal $rankings.1?.sug 'demote'
assert equal $rankings.2?.sug 'demote'

# total derived from entries when zero
let derived = (rank-stats [{name: x, count: 30}, {name: y, count: 10}] 0)
assert equal $derived.0?.name 'x'
assert equal $derived.0?.pct 75.0
assert equal $derived.1?.pct 25.0
assert equal $derived.1?.sug 'keep'

assert equal (suggest 0 0.0) 'drop'
assert equal (suggest 5 20.0) 'keep'
assert equal (suggest 1 0.5) 'demote'
assert equal (suggest 5 5.0) ''

let text = (stats-text $rankings)
assert ($text | str starts-with "rank prompt")
assert ($text | str contains '25.0%')
assert ($text | str contains 'keep')
assert equal (stats-text []) "(no stats yet)\n"

with-temp-dir {|dir|
    let path = ($dir | path join 'stats.json')
    assert equal (load-stats $path) []

    save-stats $path [{name: brk, count: 5, target: 'analysis/brk', last_ts: '2026-01-01T00:00:00+08:00'}]
    record-hit $path brk 'analysis/brk'
    let entries = (load-stats $path)
    assert equal ($entries | length) 1
    assert equal $entries.0?.count 6
    assert equal $entries.0?.target 'analysis/brk'
    assert ($entries.0?.last_ts | is-not-empty)

    record-hit $path uu 'analysis/uu'
    let after = (load-stats $path)
    assert equal ($after | length) 2
    let new = ($after | where {|e| ($e | get -o name) == 'uu'} | first)
    assert equal $new.count 1
    assert equal $new.target 'analysis/uu'
    # last_ts is RFC3339 with colon offset (not +0800)
    assert ($new.last_ts =~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2})$')

    # empty target does not clobber existing target
    record-hit $path brk ''
    let kept = (load-stats $path | where {|e| $e.name == 'brk'} | first)
    assert equal $kept.target 'analysis/brk'

    mkdir ($dir | path join 'refs')
    'x' | save --force ($dir | path join 'refs' 'a.md')
    mkdir ($dir | path join 'refs' 'sub')
    'x' | save --force ($dir | path join 'refs' 'sub' 'X.MD')

    assert (target-exists ($dir | path join 'refs') 'a')
    assert (target-exists ($dir | path join 'refs') 'sub/X')
    assert (not (target-exists ($dir | path join 'refs') 'ghost'))
    # path traversal outside refs dir is rejected
    'x' | save --force ($dir | path join 'outside.md')
    assert (not (target-exists ($dir | path join 'refs') '../outside'))
    assert (not (target-exists ($dir | path join 'refs') ($dir | path join 'outside')))
    assert (not (target-exists ($dir | path join 'refs') '/tmp/a'))

    let pruned = (prune-ghosts [
        {name: a, target: 'a', count: 2}
        {name: ghost, target: 'ghost', count: 1}
        {name: empty, count: 1}
    ] ($dir | path join 'refs'))
    assert equal ($pruned.kept | length) 1
    assert equal $pruned.kept.0?.name 'a'
    assert equal ($pruned.removed | sort) ['empty' 'ghost']
}

print 'stats-test: ok'
